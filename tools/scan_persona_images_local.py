#!/usr/bin/env python3
"""Report unused persona image objects in the isolated local Supabase stack."""

from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
DB = [
    'docker', '--host', 'unix:///var/run/docker.sock', 'exec', '-i',
    'supabase_db_team6310-phase2-verification', 'psql',
    '--host', '/var/run/postgresql', '--username', 'postgres', '--dbname', 'postgres',
    '-X', '--quiet', '--pset', 'pager=off', '--set', 'ON_ERROR_STOP=1',
]

PREPARE = '''
SET LOCAL TIME ZONE 'UTC';
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'personas' AND column_name = 'image_path'
  ) OR NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id = 'persona-images') THEN
    RAISE EXCEPTION 'Apply the persona appearance migration to the local database before scanning.';
  END IF;
END $$;
'''


def main():
    query = (ROOT / 'tools/local_sql/persona_image_cleanup_scan.sql').read_text()
    print('Local persona image cleanup candidates (report only, seven-day grace period)', flush=True)
    result = subprocess.run(
        DB, input=f'BEGIN READ ONLY;\n{PREPARE}\n{query}\nROLLBACK;\n', text=True,
    )
    raise SystemExit(result.returncode)


if __name__ == '__main__':
    main()
