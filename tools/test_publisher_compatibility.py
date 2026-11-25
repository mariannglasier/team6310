#!/usr/bin/env python3
"""Offline proposal/model checks, NOT execution tests of the PostgreSQL patch."""
import copy
from decimal import Decimal
import hashlib
import json
from pathlib import Path
import re
import unittest

import sqlparse

ROOT = Path(__file__).resolve().parents[1]


class PublicationModel:
    """Small policy oracle. IDs/amounts are synthetic, not gameplay fixtures.

    Models the intended guarantees so they can be translated into real SQL/API
    tests. It does not prove SQL compilation, locking, privileges or trigger behavior.
    """
    def __init__(self, personas=1):
        self.head = {'id': 1, 'number': 1, 'time': 1, 'personas': personas,
                     'authored': {'scenario': 'authored', 'schedule': [4, 12],
                                  'expense_name': 'authored expense', 'eligibility': False},
                     'amount': Decimal('10.00'), 'expected': Decimal('10.00')}
        self.editions = [copy.deepcopy(self.head)]
        self.observed = Decimal('10.00')
        self.clock = 1
        self.overridden = False
        self.receipts = {}
        self.active_pin = 1

    def cms(self, amount=None, text=None, **authored):
        self.head = copy.deepcopy(self.head)
        self.head.update(id=len(self.editions)+1, number=len(self.editions)+1, time=self.head['time']+1)
        if amount is not None:
            self.head['amount'] = Decimal(amount)
        if text is not None:
            self.head['authored']['scenario'] = text
        self.head['authored'].update(copy.deepcopy(authored))
        self.editions.append(copy.deepcopy(self.head))

    def refresh(self, request, value, clock, fail=False):
        if request in self.receipts:
            return self.receipts[request]
        value = Decimal(value)
        if fail or (value != self.observed and clock <= self.clock):
            raise ValueError('source validation/retrieval failure')
        old = copy.deepcopy(self.head)
        source_changed = value != self.observed
        self.overridden |= old['amount'] != old['expected']
        effective = old['amount'] if self.overridden else value
        self.observed = value
        self.clock = max(self.clock, clock)
        if source_changed or effective != old['amount']:
            self.head = copy.deepcopy(old)
            self.head.update(id=len(self.editions)+1, number=len(self.editions)+1,
                             time=old['time']+1, amount=effective, expected=effective)
            self.editions.append(copy.deepcopy(self.head))
        self.receipts[request] = self.head['id']
        return self.head['id']


class PublisherCompatibilityTests(unittest.TestCase):
    def test_refresh_then_cms_and_reverse_for_one_to_four_personas(self):
        for count in range(1, 5):
            with self.subTest(personas=count):
                m = PublicationModel(count)
                original = copy.deepcopy(m.editions[0])
                m.refresh('r1', '11', 2)
                m.cms(text='CMS text', expense_name='Renamed bill', schedule=[8, 23],
                      eligibility=True, extra_expense={'name': 'unbound authored expense', 'amount': '17.00'})
                authored = copy.deepcopy(m.head['authored'])
                m.refresh('r2', '12', 3)
                m.refresh('r3', '13', 4)
                self.assertEqual(count, m.head['personas'])
                self.assertEqual('CMS text', m.head['authored']['scenario'])
                self.assertEqual(Decimal('13'), m.head['amount'])
                self.assertEqual(authored, m.head['authored'])
                self.assertEqual(original, m.editions[0])
                self.assertEqual(1, m.active_pin)

    def test_override_is_preserved_but_observation_advances_automatically(self):
        m = PublicationModel()
        m.cms(amount='23', text='Keep this')
        m.refresh('r1', '11', 2)
        m.refresh('r2', '12', 3)
        self.assertEqual(Decimal('23'), m.head['amount'])
        self.assertEqual(Decimal('12'), m.observed)
        self.assertTrue(m.overridden)
        self.assertEqual('Keep this', m.head['authored']['scenario'])

    def test_retry_after_intervening_cms_returns_original_receipt(self):
        m = PublicationModel()
        result = m.refresh('r1', '11', 2)
        m.cms(text='newer')
        count = len(m.editions)
        self.assertEqual(result, m.refresh('r1', '11', 2))
        self.assertEqual(count, len(m.editions))
        self.assertEqual('newer', m.head['authored']['scenario'])

    def test_noop_and_failure_do_not_displace_head(self):
        m = PublicationModel()
        self.assertEqual(1, m.refresh('noop', '10', 2))
        before = copy.deepcopy(m.head)
        with self.assertRaises(ValueError):
            m.refresh('bad', '999', 3, fail=True)
        self.assertEqual(before, m.head)
        self.assertNotIn('bad', m.receipts)

    def test_serialized_publication_orders_and_stale_source_rejection(self):
        for cms_first in (False, True):
            m = PublicationModel()
            if cms_first:
                m.cms(text='edited')
                m.refresh('r1', '11', 2)
            else:
                m.refresh('r1', '11', 2)
                m.cms(text='edited')
            by_number = max(m.editions, key=lambda e: e['number'])
            by_time = max(m.editions, key=lambda e: e['time'])
            self.assertEqual(by_number['id'], by_time['id'])
            head = copy.deepcopy(m.head)
            with self.assertRaises(ValueError):
                m.refresh('stale', '9', 1)
            self.assertEqual(head, m.head)

    def test_patch_uses_captured_hosted_definition_and_only_one_existing_replacement(self):
        evidence = json.loads((ROOT / 'docs/sql/hosted_publisher_reference_20261125.json').read_text())
        self.assertEqual(evidence['definition_hash'], hashlib.md5(evidence['definition'].encode()).hexdigest())
        self.assertIn("value->>'key' <> 'D019'", evidence['definition'])
        sql = (ROOT / 'docs/sql/automatic_publisher_cms_compatibility.sql').read_text()
        replacements = re.findall(r'^CREATE OR REPLACE FUNCTION ([\w.]+)', sql, re.M)
        self.assertEqual(['public.publish_scenario_source_edition'], replacements)
        body = re.search(r'AS \$source_publisher\$(.*?)\$source_publisher\$', sql, re.S)[1]
        self.assertNotRegex(body, r'personas.*<>\s*4|jsonb_array_length\([^)]*\)<>50')
        self.assertNotIn('jsonb_array_elements(payload)', body)
        self.assertIn('source_refresh_private.receipts', body)
        self.assertIn('source_refresh_private.resolve_bindings(source_version)', body)
        self.assertIn("interval '1 microsecond'", body)
        self.assertIn('all_bindings', body)
        self.assertIn('source_changed', body)
        self.assertIn('source_refresh_freeze_version', sql)
        self.assertNotRegex(sql, r'cron\.(un|re)?schedule\s*\(')
        # Tokenization is only a lexical check, not a SQL/PLpgSQL parser.
        self.assertGreater(len(sqlparse.split(sql)), 20)


if __name__ == '__main__':
    unittest.main(verbosity=2)
