#!/usr/bin/env python3
"""Offline safety checks only. Never execute SQL or connect to a database."""
import hashlib
import json
from pathlib import Path
import re
import unittest

import sqlparse

from build_cms_installation import build, signature, strip_leading_comments

ROOT = Path(__file__).resolve().parents[1]
SQL_PATH = ROOT / 'docs/sql/install_cms_on_existing_database.sql'


def inspect_artifact(sql):
    """Reject accidental releases, historical replay, and top-level data changes.

    This is a lexical safety review, not a PostgreSQL grammar/type checker.
    The deliberate unconditional gate is part of the review candidate's contract.
    """
    statements = [strip_leading_comments(s) for s in sqlparse.split(sql)]
    statements = [s for s in statements if s]
    if statements[0] != 'BEGIN;' or sum(s.upper() == 'BEGIN;' for s in statements) != 1:
        raise ValueError('Expected one installation transaction')
    if sum(s.upper() == 'COMMIT;' for s in statements) != 1:
        raise ValueError('Expected one installation commit')
    gates = [i for i, s in enumerate(statements) if s.startswith('DO $cms_publisher_compatibility_gate$')]
    if len(gates) != 1 or "RAISE EXCEPTION USING ERRCODE='0A000'" not in statements[gates[0]]:
        raise ValueError('Missing fail-closed publisher gate')
    if re.search(r'\bIF\b', statements[gates[0]], re.I):
        raise ValueError('Publisher gate must not become a conditional acknowledgement')
    mutating = ('CREATE ', 'ALTER ', 'INSERT ', 'UPDATE ', 'DELETE ', 'DROP ', 'TRUNCATE ', 'GRANT ', 'REVOKE ')
    approved_patch = (ROOT / 'docs/sql/automatic_publisher_cms_compatibility.sql').read_text()
    approved_replacement = next(strip_leading_comments(s) for s in sqlparse.split(approved_patch)
                                if strip_leading_comments(s).startswith('CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition'))
    replacements = 0
    for i, s in enumerate(statements):
        upper = s.upper()
        if upper.startswith(mutating) and i < gates[0]:
            raise ValueError('DDL/data/privilege change before blocker')
        if re.match(r'(DROP|TRUNCATE|UPDATE|DELETE)\b', s, re.I):
            raise ValueError('Top-level destructive operation')
        if re.match(r'INSERT\b', s, re.I) and not s.startswith('INSERT INTO cms_private.publication_runtime_contract'):
            raise ValueError('Unexpected top-level data write')
        if upper.startswith('ALTER TABLE ') and not (
            s.startswith(('ALTER TABLE cms_private.', 'ALTER TABLE source_refresh_private.')) or s ==
            'ALTER TABLE public.content_versions ADD COLUMN cms_managed boolean NOT NULL DEFAULT false;'
        ):
            raise ValueError('Unexpected existing-table alteration')
        if upper.startswith('CREATE OR REPLACE '):
            replacements += 1
            if s != approved_replacement or replacements != 1:
                raise ValueError('Unapproved existing-function replacement')
        if upper.startswith('ALTER FUNCTION '):
            raise ValueError('Historical patch or blind replacement')
        if upper.startswith('CREATE FUNCTION ') and not re.match(r'CREATE FUNCTION (cms_private\.|source_refresh_private\.|public\.cms_)', s):
            raise ValueError('Existing gameplay/publisher function definition introduced')
    if replacements != 1 or '50aca7c8a1fc0f11ef05891c200d0373' not in sql:
        raise ValueError('Missing guarded hosted publisher replacement')
    functions = [s for s in statements if s.startswith('CREATE FUNCTION ')]
    signatures = [signature(s) for s in functions]
    if len(signatures) != len(set(signatures)):
        raise ValueError('Repeated function definitions: historical execution stream leaked')
    if re.search(r'RENAME TO|CREATE EXTENSION|CREATE INDEX CONCURRENTLY', sql, re.I):
        raise ValueError('Unexpected historical rename or transaction boundary')
    return statements, signatures


class InstallationArtifactTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.sql = SQL_PATH.read_text()

    def test_rendered_artifact_and_original_sources(self):
        self.assertEqual(self.sql, build())
        reference = json.loads((ROOT / 'docs/sql/cms_hosted_reference_20261125.json').read_text())
        self.assertEqual(13, len(reference['cms_source_sha256']))
        for name, expected in reference['cms_source_sha256'].items():
            self.assertEqual(expected, hashlib.sha256((ROOT / 'supabase/migrations' / name).read_bytes()).hexdigest())

    def test_standalone_transaction_and_no_existing_function_replacement(self):
        _, signatures = inspect_artifact(self.sql)
        self.assertIn('public.cms_publish_draft(uuid,integer,uuid,text,jsonb)', signatures)
        self.assertIn('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)', signatures)
        self.assertIn('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)', signatures)
        self.assertIn('public.cms_save_job(uuid,integer,uuid,uuid,jsonb)', signatures)
        self.assertFalse(any('cms_read_draft_' in s for s in signatures))

    def test_missing_blocker_is_detected(self):
        altered = re.sub(r'DO \$cms_publisher_compatibility_gate\$.*?END \$cms_publisher_compatibility_gate\$;', '', self.sql, flags=re.S)
        with self.assertRaisesRegex(ValueError, 'publisher gate'):
            inspect_artifact(altered)

    def test_existing_data_write_is_detected(self):
        altered = self.sql.replace('COMMIT;', "UPDATE public.scenarios SET title='bad';\nCOMMIT;")
        with self.assertRaisesRegex(ValueError, 'destructive'):
            inspect_artifact(altered)

    def test_publisher_replacement_is_detected(self):
        altered = self.sql.replace('COMMIT;', 'CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition(p_catalog jsonb) RETURNS uuid LANGUAGE sql AS $$ SELECT NULL::uuid $$;\nCOMMIT;')
        with self.assertRaisesRegex(ValueError, 'replacement'):
            inspect_artifact(altered)

    def test_hosted_adaptations_and_security_are_materialized(self):
        statements, _ = inspect_artifact(self.sql)
        functions = {signature(s).split('(')[0]: s for s in statements if s.startswith('CREATE FUNCTION ')}
        self.assertIn('public.capped_bill_schedule(p,v)', functions['cms_private.publication_route'])
        self.assertIn('public.capped_bill_schedule(p.persona_id,v)', functions['cms_private.publication_events'])
        self.assertNotIn("c.connamespace='public'", functions['public.cms_publication_preflight'])
        self.assertIn('IS DISTINCT FROM ROW(entry', functions['public.cms_save_persona_bundle'])
        self.assertIn("auth.role() IS DISTINCT FROM 'authenticated'", functions['cms_private.require_staff'])
        self.assertIn('pg_current_xact_id()', functions['cms_private.version_guard'])
        self.assertIn('p_revision IS DISTINCT FROM w.revision', functions['public.cms_publish_draft'])
        self.assertIn('receipt.actor', functions['public.cms_save_job'])
        self.assertIn('content_versions_number_unique', self.sql)
        self.assertIn('cms-hosted-publication-v1', functions['public.cms_publication_preflight'])
        for name, sql in functions.items():
            self.assertIn(f'REVOKE ALL ON FUNCTION {signature(sql)} FROM PUBLIC,anon,authenticated,service_role;', self.sql)
        self.assertEqual(9, sum(s.startswith('CREATE TABLE cms_private.') for s in statements))


if __name__ == '__main__':
    unittest.main(verbosity=2)
