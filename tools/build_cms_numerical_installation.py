"""Render guarded SQL Editor stages from the unchanged numerical migrations."""
import argparse
import hashlib
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'docs/sql/cms-installation'
STAGES = (
    ('02_numerical_staff_management', '20261126204049_numerical_staff_management'),
    ('03_numerical_review_read_models', '20261127194223_numerical_review_read_models'),
    ('04_numerical_source_evidence', '20261127204531_numerical_source_evidence'),
)
FUNCTION = re.compile(
    r'CREATE FUNCTION (\w+\.\w+)\s*\(([^)]*)\)\s*RETURNS (\w+)'
    r'(.*?) AS \$\$(.*?)\$\$;', re.S
)


def migration(name):
    path = ROOT / 'supabase/migrations' / f'{name}.sql'
    source = path.read_bytes()
    match = re.fullmatch(r"BEGIN;\n(.*?)\nNOTIFY pgrst,'reload schema';\nCOMMIT;\s*",
                         source.decode(), re.S)
    if not match:
        raise ValueError(f'Unexpected transaction wrapper in {path.name}')
    return match[1].strip(), hashlib.sha256(source).hexdigest()


def manifest():
    rows = []
    for stage, (_, source) in enumerate(STAGES, 2):
        body, _ = migration(source)
        functions = FUNCTION.findall(body)
        if len(functions) != body.count('CREATE FUNCTION '):
            raise ValueError(f'Unexpected function form in {source}')
        for name, args, result, attributes, sql in functions:
            arguments = [arg.split() for arg in args.split(',')] if args.strip() else []
            types = ','.join(arg_type for _, arg_type, *_ in arguments)
            names = ('ARRAY[' + ','.join(f"'{arg_name}'" for arg_name, _, *_ in arguments)
                     + ']::text[]' if arguments else 'NULL::text[]')
            defaults = [arg[2:] for arg in arguments if len(arg) > 2]
            if defaults and defaults != [['DEFAULT', 'NULL']]:
                raise ValueError(f'Unexpected default in {name}')
            default_sql = "'NULL::text'" if defaults else 'NULL::text'
            volatility = 'i' if 'IMMUTABLE' in attributes else 's' if 'STABLE' in attributes else 'v'
            language = re.search(r'LANGUAGE (\w+)', attributes)[1]
            digest = hashlib.md5(sql.encode()).hexdigest()
            rows.append(f"    ({stage}, '{name}({types})', '{digest}', '{result}', "
                        f"'{language}', '{volatility}', {str('SECURITY DEFINER' in attributes).lower()}, {names}, {default_sql})")
    return ',\n'.join(rows)


def verify(stage, functions):
    return f"""DO $cms_stage_check$
DECLARE
  expected_stage constant integer := {stage};
  status_constraint text;
  expected_status text := 'CHECK ((status = ANY (ARRAY[''confirmed''::text, ';
  geography_trigger text;
  item record;
  routine pg_proc;
  report jsonb;
BEGIN
  IF current_user <> 'postgres' OR current_database() <> 'postgres' THEN
    RAISE EXCEPTION 'CMS-STAGE-OWNER: use the intended project SQL Editor as postgres';
  END IF;
  IF to_regclass('cms_private.installations') IS NULL
     OR to_regprocedure('cms_private.verify_installation()') IS NULL THEN
    RAISE EXCEPTION 'CMS-STAGE-FOUNDATION: stage 01 must be complete';
  END IF;
  report := cms_private.verify_installation();
  IF report->>'installation' IS DISTINCT FROM 'cms-hosted-install-v1'
     OR report->>'runtime_hashes_match' IS DISTINCT FROM 'true'
     OR report->>'preservation_matches_install_time' IS DISTINCT FROM 'true' THEN
    RAISE EXCEPTION 'CMS-STAGE-FOUNDATION: reconcile the stage 01 receipt or preservation check';
  END IF;

  IF expected_stage >= 2 THEN
    expected_status := expected_status || '''paused''::text, ';
  END IF;
  expected_status := expected_status || '''ambiguous''::text, ''missing''::text])))';
  SELECT pg_get_constraintdef(oid) INTO status_constraint
  FROM pg_constraint
  WHERE conrelid='cms_private.numerical_associations'::regclass
    AND conname='numerical_associations_status_check' AND convalidated;
  IF status_constraint IS DISTINCT FROM expected_status THEN
    RAISE EXCEPTION 'CMS-STAGE-CONSTRAINT: expected the stage % association status constraint', expected_stage;
  END IF;

  SELECT pg_get_triggerdef(oid) INTO geography_trigger
  FROM pg_trigger
  WHERE tgrelid='public.jobs'::regclass AND tgname='cms_wage_geography_review';
  IF (expected_stage < 2 AND geography_trigger IS NOT NULL)
     OR (expected_stage >= 2 AND (
       geography_trigger IS DISTINCT FROM
         'CREATE TRIGGER cms_wage_geography_review AFTER UPDATE OF geography_level ON public.jobs FOR EACH ROW WHEN ((old.geography_level IS DISTINCT FROM new.geography_level)) EXECUTE FUNCTION cms_private.invalidate_wage_geography()'
       OR NOT EXISTS (
         SELECT 1 FROM pg_trigger
         WHERE tgrelid='public.jobs'::regclass AND tgname='cms_wage_geography_review'
           AND tgenabled='O' AND NOT tgisinternal
       )
     )) THEN
    RAISE EXCEPTION 'CMS-STAGE-TRIGGER: wage geography trigger does not match stage %', expected_stage;
  END IF;

  FOR item IN
    SELECT * FROM (VALUES
{functions}
    ) AS manifest(stage, signature, body_hash, result, language, volatility, definer, argument_names, defaults)
  LOOP
    SELECT * INTO routine FROM pg_proc WHERE oid=to_regprocedure(item.signature);
    IF item.stage > expected_stage THEN
      IF FOUND THEN
        RAISE EXCEPTION 'CMS-STAGE-ORDER: unexpected later object %', item.signature;
      END IF;
    ELSIF NOT FOUND
       OR md5(routine.prosrc) IS DISTINCT FROM item.body_hash
       OR format_type(routine.prorettype,NULL) IS DISTINCT FROM item.result
       OR (SELECT lanname FROM pg_language WHERE oid=routine.prolang) IS DISTINCT FROM item.language
       OR routine.provolatile::text IS DISTINCT FROM item.volatility
       OR routine.prokind <> 'f'
       OR routine.proargnames IS DISTINCT FROM item.argument_names
       OR pg_get_expr(routine.proargdefaults, 0) IS DISTINCT FROM item.defaults
       OR routine.prosecdef IS DISTINCT FROM item.definer
       OR routine.proconfig IS DISTINCT FROM ARRAY['search_path=""']
       OR pg_get_userbyid(routine.proowner)<>'postgres'
       OR has_function_privilege('anon',routine.oid,'EXECUTE')
       OR has_function_privilege('service_role',routine.oid,'EXECUTE')
       OR has_function_privilege('authenticated',routine.oid,'EXECUTE WITH GRANT OPTION')
       OR has_function_privilege('authenticated',routine.oid,'EXECUTE')
          IS DISTINCT FROM (item.signature LIKE 'public.%') THEN
      RAISE EXCEPTION 'CMS-STAGE-DEFINITION: missing or incompatible object %', item.signature;
    END IF;
  END LOOP;
END $cms_stage_check$;"""


def outputs():
    functions = manifest()
    settings = "SET LOCAL search_path = pg_catalog, public;\nSET LOCAL statement_timeout = '45s';"
    files = {}
    for stage, (label, source) in enumerate(STAGES, 2):
        body, digest = migration(source)
        files[label + '.sql'] = f"""-- Generated by tools/build_cms_numerical_installation.py.
-- Source: supabase/migrations/{source}.sql
-- SHA256: {digest}
-- Start only after stage {stage - 1:02d} has committed and passed verification.
-- Run the entire file as postgres in the intended project's SQL Editor.
BEGIN ISOLATION LEVEL REPEATABLE READ;
{settings}
SET LOCAL lock_timeout = '5s';
SELECT pg_advisory_xact_lock(6310,1115);

{verify(stage - 1, functions)}

{body}

{verify(stage, functions)}

NOTIFY pgrst,'reload schema';
COMMIT;

SELECT '{stage:02d}' AS stage, 'committed and verified' AS result;
"""
    progress = """CASE
  WHEN to_regprocedure('public.cms_numerical_field_details(uuid,text,uuid,text)') IS NOT NULL THEN 4
  WHEN to_regprocedure('public.cms_numerical_overview(uuid)') IS NOT NULL THEN 3
  WHEN to_regprocedure('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)') IS NOT NULL THEN 2
  ELSE 1
END"""
    files['verify_installation_progress.sql'] = f"""-- Generated by tools/build_cms_numerical_installation.py.
-- Read-only acceptance check. Run immediately after any successful stage.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
{settings}

{verify(progress, functions)}

SELECT installation_id, installed_at, discovery_project, status FROM cms_private.installations;
SELECT cms_private.verify_installation() AS foundation_verification;
SELECT {progress} AS last_verified_stage, 'committed and verified' AS result;
ROLLBACK;
"""
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for name, expected in outputs().items():
        path = OUTPUT / name
        if args.check:
            if not path.is_file() or path.read_text() != expected:
                parser.exit(1, f'Outdated staged installer: {path.relative_to(ROOT)}\n')
        else:
            OUTPUT.mkdir(parents=True, exist_ok=True)
            path.write_text(expected, encoding='utf-8')
    print('PASS: numerical installation stages match source migrations')


if __name__ == '__main__':
    main()
