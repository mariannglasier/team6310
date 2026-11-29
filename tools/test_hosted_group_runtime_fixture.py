#!/usr/bin/env python3
"""Offline byte-preservation checks for the seven read-only hosted captures."""
import hashlib
import json
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[1]


class HostedGroupRuntimeFixtureTests(unittest.TestCase):
    def test_capture_retains_approved_hashes_and_permissions(self):
        capture=json.loads((ROOT/'supabase/tests/fixtures/hosted-group-runtime-20261126.json').read_text())
        reference=json.loads((ROOT/'docs/sql/cms_hosted_reference_20261125.json').read_text())
        self.assertEqual(capture['project_ref'],'uucneyuspeqpygiucfvr')
        self.assertEqual(capture['connection_role'],'supabase_read_only_user')
        self.assertTrue(capture['transaction_read_only'])
        functions=capture['functions']
        self.assertEqual(len(functions),7)
        # Diagnostic LF hashes from the previous failed fixture, not a new
        # approved runtime contract. Only CRLF -> LF reproduces all seven.
        prior_lf_hashes={
            'build_bill_calendar':'2bc7e2cf83866ec1477ced0170d65ff6',
            'configure_host_session':'234600edb537bac861c77b52730b7b71',
            'control_session':'33c0176af71a263f3d33e200189db7f5',
            'credit_scheduled_paycheck':'f3841fdaba476738afbe29c01ef33c6b',
            'open_due_bill':'deb0b78d7f2de01e321a75320d31336f',
            'read_session_state':'08e31c9129817e4fe8f0c877d32ce7d6',
            'read_session_state_month':'9d71df8e36eae2adc7f433891d95e599',
        }
        self.assertEqual(set(prior_lf_hashes),{f['name'] for f in functions})
        for function in functions:
            with self.subTest(function=function['name']):
                original=next(f for f in reference['functions'] if f['schema']=='group_private' and f['signature'].replace('public.','')==function['signature'].replace('public.',''))
                self.assertEqual(hashlib.md5(function['definition'].encode()).hexdigest(),original['definition_hash'])
                self.assertEqual(function['definition_hash'],original['definition_hash'])
                for key in ('owner','acl','security_definer','proconfig','provolatile','prokind','anon_execute','authenticated_execute','service_execute'):
                    self.assertEqual(function[key],original[key],key)
                self.assertIn('\r\n',function['definition'])
                self.assertEqual(hashlib.md5(function['definition'].replace('\r\n','\n').encode()).hexdigest(),prior_lf_hashes[function['name']])


if __name__=='__main__':unittest.main(verbosity=2)
