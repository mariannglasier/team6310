"""Offline checks for the dependency-ordered manual installation artifacts."""
import unittest

import sqlparse

from build_cms_numerical_installation import OUTPUT, STAGES, migration, outputs


class NumericalInstallationTests(unittest.TestCase):
    def test_generated_files_are_current(self):
        self.assertEqual(set(outputs()), {path.name for path in OUTPUT.glob('*.sql')})
        for name, expected in outputs().items():
            self.assertEqual((OUTPUT / name).read_text(), expected, name)

    def test_each_stage_has_exact_migration_body_and_single_transaction(self):
        for number, (name, source) in enumerate(STAGES, 2):
            script = outputs()[f'{name}.sql']
            body, digest = migration(source)
            self.assertIn(digest, script)
            self.assertIn(body, script)
            self.assertLess(script.index(f'expected_stage constant integer := {number - 1}'),
                            script.index(body))
            self.assertLess(script.index(body),
                            script.index(f'expected_stage constant integer := {number}'))
            statements = [
                line for statement in sqlparse.split(script)
                for line in [next((row.strip() for row in statement.splitlines()
                                   if row.strip() and not row.startswith('--')), '')]
            ]
            self.assertEqual(1, sum(line.startswith('BEGIN ') for line in statements))
            self.assertEqual(1, statements.count('COMMIT;'))
            self.assertEqual(1, statements.count("NOTIFY pgrst,'reload schema';"))
            self.assertNotIn('archived BLS source, simulated local application', script)

    def test_progress_check_is_read_only(self):
        script = outputs()['verify_installation_progress.sql']
        self.assertIn('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;', script)
        self.assertTrue(script.endswith('ROLLBACK;\n'))
        self.assertNotIn('COMMIT;', script)
        self.assertNotIn('NOTIFY', script)


if __name__ == '__main__':
    unittest.main()
