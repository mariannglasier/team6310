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
    approved_patch = (ROOT / 'supabase/migrations/20261126051857_numerical_maintenance_publication.sql').read_text()
    approved_replacement = next(strip_leading_comments(s) for s in sqlparse.split(approved_patch)
                                if strip_leading_comments(s).startswith('CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition'))
    routing = {signature(s).split('(')[0]: s for raw in sqlparse.split(
        (ROOT / 'docs/sql/fix_individual_cms_publication_routing.sql').read_text())
        if (s := strip_leading_comments(raw)).startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))}
    approved_routing = routing['public.manage_scheduled_scenario_progression']
    approved_helper = routing['public.individual_scenario_candidates']
    replacements = set()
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
            if s not in (approved_replacement, approved_routing) or s in replacements:
                raise ValueError('Unapproved existing-function replacement')
            replacements.add(s)
        if upper.startswith('ALTER FUNCTION '):
            raise ValueError('Historical patch or blind replacement')
        if upper.startswith('CREATE FUNCTION ') and s != approved_helper and not re.match(r'CREATE FUNCTION (cms_private\.|public\.cms_|public\.numerical_refresh_state\(|public\.record_provider_observation\()', s):
            raise ValueError('Existing gameplay/publisher function definition introduced')
    if replacements != {approved_replacement, approved_routing} or '50aca7c8a1fc0f11ef05891c200d0373' not in sql:
        raise ValueError('Missing guarded publisher or committed routing replacement')
    functions = [s for s in statements if s.startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))]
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

    def test_standalone_transaction_and_only_approved_replacements(self):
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
        functions = {signature(s).split('(')[0]: s for s in statements if s.startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))}
        self.assertIn('public.capped_bill_schedule(p,v)', functions['cms_private.publication_route'])
        self.assertIn('public.capped_bill_schedule(p.persona_id,v)', functions['cms_private.publication_events'])
        self.assertNotIn("c.connamespace='public'", functions['cms_private.content_preflight'])
        self.assertIn('IS DISTINCT FROM ROW(entry', functions['public.cms_save_persona_bundle'])
        self.assertIn("auth.role() IS DISTINCT FROM 'authenticated'", functions['cms_private.require_staff'])
        self.assertIn('pg_current_xact_id()', functions['cms_private.version_guard'])
        self.assertIn('p_revision IS DISTINCT FROM w.revision', functions['cms_private.publish_content_draft'])
        self.assertIn('receipt.actor', functions['public.cms_save_job'])
        self.assertIn('content_versions_number_unique', self.sql)
        self.assertIn('cms-shared-publication-v1', functions['cms_private.content_preflight'])
        self.assertIn('require_staff()', functions['public.cms_publication_preflight'])
        self.assertIn('require_content_actor(p_version)', functions['cms_private.content_preflight'])
        for name, sql in functions.items():
            if name == 'public.publish_scenario_source_edition':
                continue  # Existing publisher grants must be preserved, not revoked.
            self.assertIn(f'REVOKE ALL ON FUNCTION {signature(sql)} FROM PUBLIC,anon,authenticated,service_role;', self.sql)
        self.assertEqual(17, sum(s.startswith('CREATE TABLE cms_private.') for s in statements))


    def test_committed_routing_definitions_and_eligibility_parity(self):
        statements, _ = inspect_artifact(self.sql)
        rendered = {signature(s).split('(')[0]: s for s in statements
                    if s.startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))}
        source = {signature(s).split('(')[0]: s for raw in sqlparse.split(
            (ROOT / 'docs/sql/fix_individual_cms_publication_routing.sql').read_text())
            if (s := strip_leading_comments(raw)).startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))}
        for name in ('public.individual_scenario_candidates', 'public.manage_scheduled_scenario_progression'):
            self.assertEqual(source[name], rendered[name])
        self.assertNotIn('library_edition', rendered['public.manage_scheduled_scenario_progression'])
        self.assertNotIn('No eligible unused scenario', rendered['public.manage_scheduled_scenario_progression'])
        self.assertIn('NEW.current_scenario_id:=selected_id', rendered['public.manage_scheduled_scenario_progression'])
        route = rendered['cms_private.publication_route']
        self.assertEqual(2, route.count('public.individual_scenario_candidates('))
        self.assertNotIn('WITH lib AS', route)
        expected_route = source['cms_private.publication_route'].replace('CREATE OR REPLACE FUNCTION','CREATE FUNCTION')
        expected_route = expected_route.replace(
            'SELECT 1 FROM public.persona_expenses e WHERE e.version_id=v AND e.persona_id=p AND e.first_due_day<=d\n AND (e.first_due_day=d OR (e.repeat_interval_days IS NOT NULL AND (d-e.first_due_day)%nullif(e.repeat_interval_days,0)=0)))',
            'SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE e.due_day=d)')
        self.assertEqual(expected_route, route)
        for code in ('SCN-PLAYABLE-CONTENT', 'SCN-ANSWER-AVAILABLE'):
            self.assertIn("('"+code+"','blocker'", rendered['cms_private.publication_rule'])
        preflight = rendered['cms_private.content_preflight']
        self.assertNotIn('cardinality(pool)<needed', preflight)
        self.assertIn('cms_private.publication_route(p_version,p.persona_id,h)', preflight)
        self.assertIn("library_key='D019' AND enabled", preflight)
        self.assertNotIn("source_refresh_private.bindings", preflight)
        self.assertIn("'public.individual_scenario_candidates(uuid,uuid,integer,boolean)'", self.sql)
        self.assertIn('CMS-INSTALL-ROUTING: committed correction definition mismatch', self.sql)
        self.assertIn("'routing_before','045c1c74b6d3cd9633129fd3f5f2821e'", self.sql)

    def test_corrected_contracts_and_preservation_exceptions_are_exact(self):
        self.assertIn("('public.manage_scheduled_scenario_progression()','a22007c5fcae17ea92de82aab53eadfb')", self.sql)
        self.assertIn("VALUES('public.individual_scenario_candidates(uuid,uuid,integer,boolean)','0bbcd309b2278b09c94386c01f2ef60a')", self.sql)
        self.assertNotIn("('public.manage_scheduled_scenario_progression()','045c1c74b6d3cd9633129fd3f5f2821e')", self.sql)
        self.assertIn("comparable #- ARRAY['routines','public.individual_scenario_candidates(uuid,uuid,integer,boolean)']", self.sql)
        self.assertIn("ARRAY['routines','public.manage_scheduled_scenario_progression()','hash']", self.sql)
        self.assertIn("entry.proname LIKE 'cms_%'", self.sql)
        self.assertIn("p.proname IN('individual_scenario_candidates','numerical_refresh_state','record_provider_observation')", self.sql)
        # The original hosted assertions and the unconditional gate are retained.
        reference = json.loads((ROOT / 'docs/sql/cms_hosted_reference_20261125.json').read_text())
        for routine in reference['functions']:
            self.assertIn(json.dumps(routine, sort_keys=True), self.sql)

    def test_routing_replacement_and_helper_tampering_are_rejected(self):
        altered = self.sql.replace('NEW.current_scenario_id:=selected_id;', 'NEW.current_scenario_id:=NULL;')
        with self.assertRaisesRegex(ValueError, 'replacement'):
            inspect_artifact(altered)
        altered = self.sql.replace('s.persona_intent=p', '(s.persona_intent=p OR s.persona_intent IS NULL)')
        with self.assertRaisesRegex(ValueError, 'function definition'):
            inspect_artifact(altered)

    def test_maintenance_lifecycle_replaces_catalog_authority(self):
        statements, _ = inspect_artifact(self.sql)
        functions = {signature(s).split('(')[0]: s for s in statements if s.startswith(('CREATE FUNCTION ', 'CREATE OR REPLACE FUNCTION '))}
        publisher = functions['public.publish_scenario_source_edition']
        for required in ('cms_private.require_maintenance()', 'cms_private.create_content_draft(',
                         'cms_private.verify_numerical_graph(', 'cms_private.content_preflight(',
                         'cms_private.publish_content_draft(', 'cms_private.numerical_operations'):
            self.assertIn(required, publisher)
        self.assertNotIn("settings->'cards'", publisher)
        self.assertNotIn('INSERT INTO public.scenarios', publisher)
        self.assertNotIn('CREATE SCHEMA source_refresh_private', self.sql)
        self.assertIn('cms_private.copy_associations(p_source,v)', functions['cms_private.create_content_draft'])
        self.assertIn('require_staff()', functions['public.cms_create_draft'])
        self.assertIn('auth.uid() IS NOT NULL', functions['cms_private.require_maintenance'])
        self.assertIn('minimum_wage_year', publisher)
        self.assertIn('association_definition', publisher)
        self.assertIn('before_state', self.sql)
        self.assertIn("'''' ORDER BY", functions['cms_private.installation_snapshot'])

    def test_gate_remains_byte_identical(self):
        gate = re.search(r'DO \$cms_publisher_compatibility_gate\$.*?END \$cms_publisher_compatibility_gate\$;', self.sql, re.S)[0]
        self.assertEqual('7b87d46793b1789d8ff713eec72c8465ef204197c52f5bb9d9356cc6674e30b5', hashlib.sha256(gate.encode()).hexdigest())

    def test_unrelated_gameplay_replacement_is_rejected(self):
        altered = self.sql.replace('COMMIT;', 'CREATE OR REPLACE FUNCTION public.submit_employment_action() RETURNS void LANGUAGE sql AS $$ SELECT NULL $$;\nCOMMIT;')
        with self.assertRaisesRegex(ValueError, 'replacement'):
            inspect_artifact(altered)


if __name__ == '__main__':
    unittest.main(verbosity=2)
