#!/usr/bin/env python3
"""Render a standalone, currently blocked CMS installer. Never connects to a DB.

Resolve the final CMS definitions, not the historical migration execution stream.
Requires the already-installed sqlparse package for lexical statement separation.
Run from any directory: python3 tools/build_cms_installation.py [--check].
"""
from pathlib import Path
import hashlib
import json
import re
import sys

import sqlparse

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'docs/sql/install_cms_on_existing_database.sql'
REFERENCE = ROOT / 'docs/sql/cms_hosted_reference_20261125.json'
MIGRATIONS = sorted((ROOT / 'supabase/migrations').glob('*cms*.sql'))
COMPATIBILITY = ROOT / 'docs/sql/automatic_publisher_cms_compatibility.sql'
ROUTING_FIX = ROOT / 'docs/sql/fix_individual_cms_publication_routing.sql'
HOSTED_PUBLISHER = ROOT / 'docs/sql/hosted_publisher_reference_20261125.json'


def strip_leading_comments(statement):
    return re.sub(r'\A(?:\s|--[^\n]*(?:\n|$)|/\*.*?\*/)*', '', statement, flags=re.S)


def replace_once(text, old, new):
    if text.count(old) != 1:
        raise ValueError(f'Expected one source anchor: {old!r}')
    return text.replace(old, new)


def signature(definition):
    match = re.search(r'FUNCTION\s+([\w.]+)\((.*?)\)\s*RETURNS', definition, re.I | re.S)
    parameters = [p.strip().split()[1] for p in match[2].split(',') if p.strip()]
    return match[1] + '(' + ','.join(parameters) + ')'


def reference_json(reference):
    # One object per line keeps the embedded catalog inspectable without making
    # the installation depend on an external file at execution time.
    sections = []
    for key in ('columns', 'constraints', 'indexes', 'triggers', 'policies', 'defaults', 'functions'):
        rows = reference[key]
        sections.append(json.dumps(key) + ': [\n' + ',\n'.join(json.dumps(x, sort_keys=True) for x in rows) + '\n]')
    return '{\n' + ',\n'.join(sections) + '\n}'


def build():
    if len(MIGRATIONS) != 13:
        raise ValueError('Review the source inventory: expected exactly 13 original CMS files')
    reference = json.loads(REFERENCE.read_text())
    hosted_publisher = json.loads(HOSTED_PUBLISHER.read_text())
    if hashlib.md5(hosted_publisher['definition'].encode()).hexdigest() != hosted_publisher['definition_hash']:
        raise ValueError('Captured hosted publisher evidence changed')
    compatibility_statements = [strip_leading_comments(s) for s in sqlparse.split(COMPATIBILITY.read_text())]
    compatibility_statements = [s for s in compatibility_statements if s and s.upper() not in ('BEGIN;', 'COMMIT;') and not s.upper().startswith('SET LOCAL ')]
    replacement = next(s for s in compatibility_statements if s.startswith('CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition'))
    new_body = re.search(r'AS \$source_publisher\$(.*?)\$source_publisher\$', replacement, re.S)[1]
    old_body = re.search(r'AS \$function\$(.*?)\$function\$', hosted_publisher['definition'], re.S)
    canonical_new = hosted_publisher['definition'][:old_body.start(1)] + new_body + hosted_publisher['definition'][old_body.end(1):]
    # Prediction from the captured formatter/signature and proposed literal body,
    # never regeneration from arbitrary installed definitions. Execution must prove it.
    publisher_hash = hashlib.md5(canonical_new.encode()).hexdigest()
    actual_sources = {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in MIGRATIONS}
    if actual_sources != reference['cms_source_sha256']:
        raise ValueError('Original CMS reference migrations changed; review before rendering')
    functions = {}
    tables = []
    origins = {}
    for path in MIGRATIONS:
        for statement in sqlparse.split(path.read_text()):
            statement = strip_leading_comments(statement)
            match = re.match(r'CREATE (?:OR REPLACE )?FUNCTION ([\w.]+)', statement, re.I)
            if match:
                functions[match[1]] = re.sub(r'CREATE OR REPLACE FUNCTION', 'CREATE FUNCTION', statement, count=1, flags=re.I)
                origins[match[1]] = path.name
            if re.match(r'CREATE TABLE ', statement, re.I):
                tables.append(re.sub(r'CREATE TABLE IF NOT EXISTS ', 'CREATE TABLE ', statement, count=1, flags=re.I))

    # The separately committed correction is authoritative, not reimplemented.
    routing_functions = {}
    for statement in sqlparse.split(ROUTING_FIX.read_text()):
        statement = strip_leading_comments(statement)
        match = re.match(r'CREATE (?:OR REPLACE )?FUNCTION ([\w.]+)', statement, re.I)
        if match:
            routing_functions[match[1]] = statement
    expected_routing = {'public.individual_scenario_candidates',
                        'public.manage_scheduled_scenario_progression',
                        'cms_private.publication_route', 'cms_private.publication_rule',
                        'public.cms_publication_preflight'}
    if set(routing_functions) != expected_routing:
        raise ValueError('Review the committed routing correction inventory')
    for name, definition in routing_functions.items():
        functions[name] = re.sub(r'CREATE OR REPLACE FUNCTION', 'CREATE FUNCTION', definition, count=1)
        origins[name] = str(ROUTING_FIX.relative_to(ROOT))
    # The trigger is the only additional replacement. CREATE OR REPLACE retains
    # its hosted ownership/ACL/trigger bindings; helper/RPCs are new CMS objects.
    functions['public.manage_scheduled_scenario_progression'] = routing_functions['public.manage_scheduled_scenario_progression']
    old_trigger = next(f for f in reference['functions']
                       if f['signature'] == 'manage_scheduled_scenario_progression()' and f['schema'] == 'public')
    def body(definition):
        return re.search(r'AS (\$[\w]*\$)(.*?)\1', definition, re.S)[2]
    # PostgreSQL's canonical trigger header is unchanged. Only its literal body
    # comes from the committed fix. No installed definition is blessed at runtime.
    trigger_canonical = ("CREATE OR REPLACE FUNCTION public.manage_scheduled_scenario_progression()\n"
                         " RETURNS trigger\n LANGUAGE plpgsql\n SECURITY DEFINER\n SET search_path TO ''\nAS $function$"
                         + body(functions['public.manage_scheduled_scenario_progression']) + "$function$\n")
    trigger_hash = hashlib.md5(trigger_canonical.encode()).hexdigest()
    helper_canonical = ("CREATE OR REPLACE FUNCTION public.individual_scenario_candidates(v uuid, p uuid, d integer, employed boolean)\n"
                        " RETURNS TABLE(scenario_id uuid, scheduled boolean)\n LANGUAGE sql\n STABLE\n SET search_path TO ''\nAS $function$"
                        + body(functions['public.individual_scenario_candidates']) + "$function$\n")
    helper_hash = hashlib.md5(helper_canonical.encode()).hexdigest()

    # Fold the two definition-sensitive historical patches into final source.
    functions['public.cms_create_draft'] = replace_once(functions['public.cms_create_draft'], ' AND NOT cms_managed', '')
    functions['public.cms_create_draft'] = replace_once(functions['public.cms_create_draft'], ' RETURN v;', ''' INSERT INTO cms_private.choice_order(version_id,choice_id,position)
 SELECT v,l.draft_id,o.position FROM source_refresh_private.choice_positions(p_source) o
 JOIN cms_private.lineage l ON l.version_id=v AND l.table_name='choices' AND l.source_id=o.choice_id
 ;
 PERFORM source_refresh_private.ensure_snapshot(v,p_source);
 RETURN v;''')
    functions['public.cms_save_persona_bundle'] = replace_once(
        functions['public.cms_save_persona_bundle'],
        'WHERE expense_id = expense AND persona_id = pid AND version_id = p_version;',
        '''WHERE expense_id = expense AND persona_id = pid AND version_id = p_version
      AND ROW(name,amount,first_due_day,repeat_interval_days,late_fee_amount)
        IS DISTINCT FROM ROW(entry->>'name',cms_private.persona_money(entry->'amount'),
          (entry->>'first_due_day')::smallint,(entry->>'repeat_interval_days')::smallint,
          cms_private.persona_money(entry->'late_fee_amount'));''')

    # Materialize one reader with the final wire shape. There are no historical
    # public reader aliases and no rename/patch statements in the install stream.
    functions['public.cms_read_draft'] = '''CREATE FUNCTION public.cms_read_draft(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE w cms_private.workspaces;
BEGIN
 PERFORM cms_private.require_staff();
 SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version;
 RETURN jsonb_build_object(
 'workspace',to_jsonb(w),
 'edition',(SELECT to_jsonb(v) FROM public.content_versions v WHERE version_id=p_version),
 'publication',(SELECT result FROM cms_private.publications WHERE version_id=p_version),
 'scenarios',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.title,s.scenario_id) FROM public.scenarios s WHERE version_id=p_version),'[]'::jsonb),
 'categories',coalesce((SELECT jsonb_agg(jsonb_build_object('category_id',category_id,'name',name) ORDER BY name) FROM public.categories),'[]'::jsonb),
 'choices',coalesce((SELECT jsonb_agg(to_jsonb(c) ORDER BY coalesce(o.position,0),c.choice_id) FROM public.choices c LEFT JOIN cms_private.choice_order o USING(choice_id) WHERE c.version_id=p_version),'[]'::jsonb),
 'facts',coalesce((SELECT jsonb_agg(to_jsonb(f) ORDER BY scenario_id,fact_role) FROM public.scenario_fact_copy f WHERE version_id=p_version),'[]'::jsonb),
 'personas',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.name,p.persona_id) FROM public.personas p WHERE version_id=p_version),'[]'::jsonb),
 'expenses',coalesce((SELECT jsonb_agg(to_jsonb(e) ORDER BY e.first_due_day,e.name,e.expense_id) FROM public.persona_expenses e WHERE version_id=p_version),'[]'::jsonb),
 'bill_links',coalesce((SELECT jsonb_agg(to_jsonb(l) ORDER BY l.expense_id) FROM public.scenario_bill_links l WHERE version_id=p_version),'[]'::jsonb),
 'jobs',coalesce((SELECT jsonb_agg(to_jsonb(j) ORDER BY title,job_id) FROM public.jobs j WHERE version_id=p_version),'[]'::jsonb));
END $$;'''

    # Adapt only CMS analysis to actual individual bill occurrences. Keep the
    # existing stricter publication collision guard and group scheduling intact.
    functions['cms_private.publication_route'] = replace_once(functions['cms_private.publication_route'],
        '''SELECT 1 FROM public.persona_expenses e WHERE e.version_id=v AND e.persona_id=p AND e.first_due_day<=d
 AND (e.first_due_day=d OR (e.repeat_interval_days IS NOT NULL AND (d-e.first_due_day)%nullif(e.repeat_interval_days,0)=0)))''',
        'SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE e.due_day=d)')
    functions['cms_private.publication_events'] = replace_once(functions['cms_private.publication_events'],
        '''SELECT l.scenario_id,e.persona_id,d,h,'bill:'||e.expense_id::text FROM public.persona_expenses e
 JOIN public.scenario_bill_links l ON l.expense_id=e.expense_id AND l.version_id=v
 CROSS JOIN LATERAL generate_series(e.first_due_day::integer,30,coalesce(nullif(e.repeat_interval_days,0)::integer,31)) d
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE e.version_id=v''',
        '''SELECT l.scenario_id,p.persona_id,e.due_day,h,'bill:'||e.expense_id::text FROM public.personas p
 CROSS JOIN LATERAL public.capped_bill_schedule(p.persona_id,v) e
 JOIN public.scenario_bill_links l ON l.expense_id=e.expense_id AND l.version_id=v
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE p.version_id=v''')
    functions['public.cms_publication_preflight'] = replace_once(functions['public.cms_publication_preflight'],
        "c.contype='f' AND c.connamespace='public'::regnamespace", "c.contype='f'")
    functions['public.cms_publication_preflight'] = replace_once(functions['public.cms_publication_preflight'],
        "ELSIF x.conrelid::regclass::text NOT LIKE 'cms_private.%' THEN",
        "ELSIF x.conrelid::regclass::text NOT LIKE 'cms_private.%' AND x.conrelid IS DISTINCT FROM to_regclass('source_refresh_private.bindings') THEN")
    functions['public.cms_delete_draft'] = replace_once(functions['public.cms_delete_draft'],
        "'cms_private.choice_order'::regclass];",
        "'cms_private.choice_order'::regclass,to_regclass('source_refresh_private.bindings')];")
    functions['public.cms_delete_draft'] = replace_once(functions['public.cms_delete_draft'],
        "ARRAY['cms_private.choice_order','cms_private.receipts'",
        "ARRAY['source_refresh_private.bindings','cms_private.choice_order','cms_private.receipts'")
    functions['cms_private.publication_rule'] = replace_once(functions['cms_private.publication_rule'],
        '`scenario_edition_prices` is copied compatibility data; inspected local employment uses its existing clothing constant. Do not invent a price binding or new preflight requirement.',
        'Edition prices are copied without changing the source snapshot. Individual clothing uses the pinned edition price; hosted group clothing still uses its existing $60 behavior. No gameplay change is installed.')

    # Rule/validator generation changes explicitly identify this forward contract.
    for name in ('public.cms_publication_preflight', 'public.cms_publish_draft'):
        functions[name] = functions[name].replace('cms-publication-v2', 'cms-hosted-publication-v1')
    functions['public.cms_publish_draft'] = replace_once(functions['public.cms_publish_draft'],
        ' instant:=clock_timestamp();',
        " instant:=greatest(clock_timestamp(),(SELECT max(published_at)+interval '1 microsecond' FROM public.content_versions WHERE status='published'));")
    functions['public.cms_publish_draft'] = replace_once(functions['public.cms_publish_draft'],
        ' PERFORM cms_private.require_staff();',
        " PERFORM cms_private.require_staff();\n IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Retry publication in READ COMMITTED' USING ERRCODE='40001'; END IF;")
    functions['public.cms_publication_preflight'] = replace_once(functions['public.cms_publication_preflight'],
        ' PERFORM cms_private.require_staff();',
        """ PERFORM cms_private.require_staff();
 IF EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=p_version AND library_key='D019' AND enabled) THEN
  f:=f||jsonb_build_array(cms_private.publication_finding('REL-CONSTRAINT',jsonb_build_array(jsonb_build_object('version_id',p_version,'library_key','D019')),'D019 is retired. Do not reactivate it in a new publication.','database')); END IF;""")
    functions['cms_private.content_guard'] = replace_once(functions['cms_private.content_guard'],
        '  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND cms_managed) THEN',
        """  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND status='published' AND published_at IS NOT NULL) THEN
   RAISE EXCEPTION 'Published edition content is immutable'; END IF;
  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND cms_managed) THEN""")

    inventory = '-- Routing correction SHA256 ' + hashlib.sha256(ROUTING_FIX.read_bytes()).hexdigest() + '\n' + '\n'.join('-- ' + p.name + ' SHA256 ' + hashlib.sha256(p.read_bytes()).hexdigest() for p in MIGRATIONS)
    header = '''-- CAC CMS forward-installation candidate, revision cms-hosted-install-v1.
-- STATUS: BLOCKED. The publisher compatibility gate below intentionally raises
-- before ANY installation DDL. Do not delete/bypass it to install this candidate.
-- Automatic refresh stays enabled. A proposed guarded publisher replacement is
-- embedded AFTER the retained gate, together with the verified routing correction.
-- No installation SQL has been executed. This file is NOT release-ready.
-- Target: project uucneyuspeqpygiucfvr; PostgreSQL 17.11 discovery 2026-11-25.
-- Read docs/cms-existing-database-installation.md first. Backup and demonstrated
-- isolated restoration, publisher compatibility approval and execution tests
-- remain release prerequisites. No migration ledger is changed or repaired.
-- SQL Editor: eventual approved release must be selected/executed IN FULL as
-- postgres. Never run individual highlighted sections. No psql meta-commands.
-- One explicit transaction; no concurrent indexes, extensions, reset or seed.
-- Rows/IDs/obligations/numbers/ACLs survive unchanged. The captured publisher body
-- and routing trigger are the only existing-function replacements. Their hashes and
-- before/after preservation snapshots are separately recorded.
-- Re-execution/partial CMS state is rejected, never repaired or overwritten.
-- The source files below are immutable references, NOT an execution manifest.
'''
    preflight = '''
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = pg_catalog, public;

-- 1. Compare actual catalog effects, not migration-history identifiers.
DO $cms_preconditions$
DECLARE
 reference constant jsonb := $cms_reference$REFERENCE_JSON$cms_reference$::jsonb;
 actual jsonb; expected jsonb; item jsonb; oid_value oid; section text;
BEGIN
 IF current_setting('server_version_num')::integer <> 170011 THEN
  RAISE EXCEPTION 'CMS-INSTALL-VERSION: expected reviewed PostgreSQL 17.11'; END IF;
 IF current_user <> 'postgres' OR current_database() <> 'postgres' THEN
  RAISE EXCEPTION 'CMS-INSTALL-IDENTITY: use the verified project SQL Editor postgres role'; END IF;
 IF current_setting('transaction_read_only')::boolean THEN
  RAISE EXCEPTION 'CMS-INSTALL-READ-ONLY: installation requires a separately authorized writer'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(ARRAY['plpgsql','pgcrypto','supabase_vault','pg_cron','pg_net']) e
    WHERE NOT EXISTS(SELECT 1 FROM pg_extension WHERE extname=e)) THEN
  RAISE EXCEPTION 'CMS-INSTALL-EXTENSION: required existing extension missing; none will be installed'; END IF;
 IF to_regclass('auth.users') IS NULL OR to_regprocedure('auth.uid()') IS NULL
  OR to_regprocedure('auth.role()') IS NULL OR to_regprocedure('auth.jwt()') IS NULL
  OR (SELECT count(*) FROM pg_roles WHERE rolname IN('anon','authenticated','service_role','postgres'))<>4 THEN
  RAISE EXCEPTION 'CMS-INSTALL-AUTH: expected existing Auth/role prerequisites missing'; END IF;
 IF (SELECT count(*) FROM cron.job WHERE jobname IN('refresh-scenario-prices-monthly','refresh-explorer-statistics-monthly')
     AND position('https://uucneyuspeqpygiucfvr.supabase.co/' IN command)>0) <> 2 THEN
  RAISE EXCEPTION 'CMS-INSTALL-PROJECT: expected project refresh endpoint metadata not found'; END IF;
 IF to_regnamespace('cms_private') IS NOT NULL
  OR EXISTS(SELECT 1 FROM pg_proc WHERE proname LIKE 'cms_%')
  OR EXISTS(SELECT 1 FROM pg_trigger WHERE tgname LIKE 'cms_%')
  OR EXISTS(SELECT 1 FROM pg_attribute WHERE attrelid='public.content_versions'::regclass AND attname='cms_managed' AND NOT attisdropped)
  OR to_regclass('public.content_versions_number_unique') IS NOT NULL THEN
  RAISE EXCEPTION 'CMS-INSTALL-EXISTING: CMS/partial state exists; investigate, do not rerun'; END IF;

 SELECT jsonb_agg(jsonb_build_object('table',c.oid::regclass::text,'name',a.attname,
  'type',format_type(a.atttypid,a.atttypmod),'not_null',a.attnotnull,'identity',a.attidentity,
  'generated',a.attgenerated,'default',pg_get_expr(d.adbin,d.adrelid))) INTO actual
 FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace
 LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
 WHERE n.nspname IN('public','group_private') AND c.relkind IN('r','p','v','m','S') AND a.attnum>0 AND NOT a.attisdropped;
 SELECT jsonb_agg(value ORDER BY value::text) INTO actual FROM jsonb_array_elements(actual);
 SELECT jsonb_agg(value ORDER BY value::text) INTO expected FROM jsonb_array_elements(reference->'columns');
 IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'CMS-INSTALL-COLUMNS: hosted schema drift; compare discovery metadata'; END IF;
 IF EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('public','group_private') AND c.relkind='r'
   AND (pg_get_userbyid(c.relowner)<>'postgres' OR NOT c.relrowsecurity)) THEN
  RAISE EXCEPTION 'CMS-INSTALL-TABLE-SECURITY: owner or RLS differs'; END IF;

 FOREACH section IN ARRAY ARRAY['constraints','indexes','triggers','policies','defaults'] LOOP
  CASE section
  WHEN 'constraints' THEN
   SELECT jsonb_agg(jsonb_build_object('table',conrelid::regclass::text,'name',conname,'type',contype,
    'validated',convalidated,'definition',pg_get_constraintdef(oid))) INTO actual FROM pg_constraint
    WHERE connamespace IN(SELECT oid FROM pg_namespace WHERE nspname IN('public','group_private','supabase_migrations'));
  WHEN 'indexes' THEN
   SELECT jsonb_agg(jsonb_build_object('schema',schemaname,'table',tablename,'name',indexname,'definition',indexdef)) INTO actual
    FROM pg_indexes WHERE schemaname IN('public','group_private','supabase_migrations');
  WHEN 'triggers' THEN
   SELECT jsonb_agg(jsonb_build_object('table',tgrelid::regclass::text,'name',tgname,'enabled',tgenabled,
    'function',tgfoid::regprocedure::text,'definition',pg_get_triggerdef(t.oid))) INTO actual
    FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE NOT tgisinternal AND n.nspname IN('public','group_private');
  WHEN 'policies' THEN
   SELECT jsonb_agg(to_jsonb(p)) INTO actual FROM pg_policies p WHERE schemaname IN('public','group_private');
  WHEN 'defaults' THEN
   SELECT jsonb_agg(jsonb_build_object('owner',pg_get_userbyid(defaclrole),'schema',defaclnamespace::regnamespace::text,
    'kind',defaclobjtype,'acl',defaclacl::text)) INTO actual FROM pg_default_acl;
  END CASE;
  SELECT jsonb_agg(value ORDER BY value::text) INTO actual FROM jsonb_array_elements(actual);
  SELECT jsonb_agg(value ORDER BY value::text) INTO expected FROM jsonb_array_elements(reference->section);
  IF actual IS DISTINCT FROM expected THEN RAISE EXCEPTION 'CMS-INSTALL-CATALOG: % differs from discovery',section; END IF;
 END LOOP;

 IF (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname IN('public','group_private') AND p.prokind IN('f','p')) <> jsonb_array_length(reference->'functions') THEN
  RAISE EXCEPTION 'CMS-INSTALL-FUNCTION-SET: unexpected function additions/removals'; END IF;
 FOR item IN SELECT value FROM jsonb_array_elements(reference->'functions') LOOP
  oid_value:=to_regprocedure(CASE WHEN item->>'schema'='public' THEN 'public.' ELSE '' END || (item->>'signature'));
  IF oid_value IS NULL THEN RAISE EXCEPTION 'CMS-INSTALL-FUNCTION: missing %',item->>'signature'; END IF;
  IF md5(pg_get_functiondef(oid_value)) IS DISTINCT FROM item->>'definition_hash'
   OR (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid=oid_value) IS DISTINCT FROM item->>'owner'
   OR (SELECT proacl::text FROM pg_proc WHERE oid=oid_value) IS DISTINCT FROM item->>'acl'
   OR has_function_privilege('anon',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'anon_execute')::boolean
   OR has_function_privilege('authenticated',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'authenticated_execute')::boolean
   OR has_function_privilege('service_role',oid_value,'EXECUTE') IS DISTINCT FROM (item->>'service_execute')::boolean THEN
    RAISE EXCEPTION 'CMS-INSTALL-FUNCTION-DRIFT: body/owner/ACL differs for %',item->>'signature'; END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM public.content_versions GROUP BY version_number HAVING count(*)>1)
  OR (SELECT coalesce(max(version_number),0) FROM public.content_versions)>=32767 THEN
  RAISE EXCEPTION 'CMS-INSTALL-ALLOCATION: duplicate numbers or exhausted smallint; no historical renumbering allowed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL)
  OR (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1)
   IS DISTINCT FROM (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY published_at DESC,version_id LIMIT 1) THEN
  RAISE EXCEPTION 'CMS-INSTALL-HEADS: current individual/group publication heads do not agree'; END IF;
END $cms_preconditions$;

-- 2. RELEASE BLOCKER. This is not a user-configurable acknowledgement switch.
-- The exact observed publisher body is pinned above, including D019 retirement.
-- Even that known body cannot preserve arbitrary CMS edits, accepts exactly four
-- personas, and can publish a regenerated higher-number default outside CMS.
-- Shared locking prevents collisions, not this semantic loss or head-time race.
-- Neither disabling refresh nor blessing this body is authorized. A reviewed
-- compatible publisher contract AND isolated execution evidence must precede
-- a new installer revision. Keep this gate intact in this review candidate.
DO $cms_publisher_compatibility_gate$
BEGIN
 RAISE EXCEPTION USING ERRCODE='0A000',
  MESSAGE='CMS-INSTALL-BLOCKED: automatic publisher/CMS coexistence is unresolved; nothing was installed',
  DETAIL='The current publisher rebuilds fixed catalog content, can supersede CMS-authored editions, requires four personas, and uses transaction-start publication time. Its hosted D019 retirement must also survive.',
  HINT='Do not bypass this gate. Approve the compatibility contract, demonstrate recovery and isolated rehearsal, then review a new artifact revision.';
END $cms_publisher_compatibility_gate$;

-- 3. Candidate installation below is intentionally unreachable on this revision.
-- Serialize with the existing publisher before any content table lock. Short
-- timeouts bound waits; an approved rollout still needs an operational window.
SELECT pg_advisory_xact_lock(6310,1115);
LOCK TABLE public.content_versions IN ACCESS EXCLUSIVE MODE;
DO $cms_lock_existing$
DECLARE r record;
BEGIN
 FOR r IN SELECT c.oid FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('public','group_private','supabase_migrations') AND c.relkind='r'
   AND c.oid<>'public.content_versions'::regclass ORDER BY c.oid LOOP
  EXECUTE format('LOCK TABLE %s IN SHARE MODE',r.oid::regclass);
 END LOOP;
 LOCK TABLE cron.job IN SHARE MODE;
END $cms_lock_existing$;

CREATE SCHEMA cms_private AUTHORIZATION postgres;
REVOKE ALL ON SCHEMA cms_private FROM PUBLIC,anon,authenticated,service_role;
'''.replace('REFERENCE_JSON', reference_json(reference))

    snapshot = '''CREATE FUNCTION cms_private.installation_snapshot() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r record; total bigint; fingerprint text; relations jsonb:='{}'; routines jsonb; policies jsonb; triggers jsonb; defaults jsonb; constraints_state jsonb; indexes_state jsonb;
BEGIN
 FOR r IN SELECT c.oid,n.nspname,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE c.relkind='r' AND (n.nspname IN('public','group_private','supabase_migrations') OR (n.nspname='cron' AND c.relname='job')) ORDER BY c.oid LOOP
  EXECUTE format('SELECT count(*),md5(coalesce(string_agg(md5((to_jsonb(t)-%L::text[])::text),'''' ORDER BY md5((to_jsonb(t)-%L::text[])::text)),'''')) FROM %I.%I t',
   CASE WHEN r.nspname='public' AND r.relname='content_versions' THEN ARRAY['cms_managed'] ELSE ARRAY[]::text[] END,
   CASE WHEN r.nspname='public' AND r.relname='content_versions' THEN ARRAY['cms_managed'] ELSE ARRAY[]::text[] END,r.nspname,r.relname)
   INTO total,fingerprint;
  relations:=relations||jsonb_build_object(r.nspname||'.'||r.relname,jsonb_build_object('rows',total,'hash',fingerprint,
   'owner',(SELECT pg_get_userbyid(relowner) FROM pg_class WHERE oid=r.oid),
   'acl',(SELECT relacl::text FROM pg_class WHERE oid=r.oid),
   'column_acls',(SELECT jsonb_object_agg(attname,attacl::text) FROM pg_attribute WHERE attrelid=r.oid AND attnum>0 AND NOT attisdropped AND attname<>'cms_managed'),
   'rls',(SELECT relrowsecurity FROM pg_class WHERE oid=r.oid),
   'force_rls',(SELECT relforcerowsecurity FROM pg_class WHERE oid=r.oid)));
 END LOOP;
 SELECT jsonb_object_agg(p.oid::regprocedure::text,jsonb_build_object('hash',md5(pg_get_functiondef(p.oid)),
  'owner',pg_get_userbyid(p.proowner),'acl',p.proacl::text)) INTO routines
 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
 WHERE n.nspname IN('public','group_private') AND p.prokind IN('f','p') AND p.proname NOT LIKE 'cms_%';
 SELECT jsonb_agg(to_jsonb(p) ORDER BY schemaname,tablename,policyname) INTO policies FROM pg_policies p WHERE schemaname IN('public','group_private');
 SELECT jsonb_agg(jsonb_build_object('table',tgrelid::regclass::text,'name',tgname,'enabled',tgenabled,'definition',pg_get_triggerdef(t.oid)) ORDER BY tgrelid,tgname) INTO triggers
 FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE NOT tgisinternal AND n.nspname IN('public','group_private') AND tgname NOT LIKE 'cms_%';
 SELECT jsonb_agg(jsonb_build_array(defaclrole,defaclnamespace,defaclobjtype,defaclacl::text) ORDER BY oid) INTO defaults FROM pg_default_acl;
 SELECT jsonb_agg(jsonb_build_array(conrelid::regclass::text,conname,convalidated,pg_get_constraintdef(c.oid)) ORDER BY c.oid)
  INTO constraints_state FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname IN('public','group_private','supabase_migrations');
 SELECT jsonb_agg(to_jsonb(i) ORDER BY schemaname,indexname) INTO indexes_state FROM pg_indexes i
  WHERE schemaname IN('public','group_private','supabase_migrations') AND NOT(schemaname='public' AND indexname='content_versions_number_unique');
 RETURN jsonb_build_object('relations',relations,'routines',routines,'policies',policies,'triggers',triggers,'default_privileges',defaults,
  'constraints',constraints_state,'indexes',indexes_state);
END $$;
REVOKE ALL ON FUNCTION cms_private.installation_snapshot() FROM PUBLIC,anon,authenticated,service_role;
DO $cms_capture_before$
BEGIN
 PERFORM set_config('cac.cms_installation_before',cms_private.installation_snapshot()::text,true);
END $cms_capture_before$;
ALTER TABLE public.content_versions ADD COLUMN cms_managed boolean NOT NULL DEFAULT false;
CREATE UNIQUE INDEX content_versions_number_unique ON public.content_versions(version_number);
'''
    installs = '''CREATE TABLE cms_private.installations (
 installation_id text PRIMARY KEY,
 installed_at timestamptz NOT NULL,
 installed_by name NOT NULL,
 discovery_project text NOT NULL,
 preservation_snapshot jsonb NOT NULL,
 before_snapshot jsonb NOT NULL,
 approved_changes jsonb NOT NULL,
 installed_definitions jsonb NOT NULL,
 status text NOT NULL CHECK(status='installed')
);'''
    chunks = [header, inventory, preflight, snapshot, '\n-- 4. Final private persistence, defined once.\n', *tables, installs]
    table_names = [re.search(r'CREATE TABLE ([\w.]+)', t)[1] for t in tables] + ['cms_private.installations']
    for name in table_names:
        chunks.extend([f'ALTER TABLE {name} ENABLE ROW LEVEL SECURITY;', f'REVOKE ALL ON {name} FROM PUBLIC,anon,authenticated,service_role;'])

    # SQL-language functions resolve callees immediately: install helpers first.
    order = ['public.individual_scenario_candidates','public.manage_scheduled_scenario_progression','cms_private.require_staff','cms_private.version_guard','cms_private.content_guard',
             'cms_private.persona_money','cms_private.job_history','cms_private.immutable_publication',
             'cms_private.publication_rule','cms_private.publication_finding','cms_private.publication_heads',
             'cms_private.publication_money','cms_private.publication_route','cms_private.publication_events',
             'cms_private.publication_group_questions']
    order += [name for name in functions if name not in order]
    chunks.append('\n-- 5. Final RPCs and helpers, including the committed routing trigger replacement.\n')
    for name in order:
        chunks += [f'-- Reference: {origins[name]}; final definition (see adaptation audit).', functions[name],
                   f'REVOKE ALL ON FUNCTION {signature(functions[name])} FROM PUBLIC,anon,authenticated,service_role;']
        if name.startswith('public.cms_'):
            chunks.append(f'GRANT EXECUTE ON FUNCTION {signature(functions[name])} TO authenticated;')

    runtime_names = {
        'manage_scheduled_scenario_progression','submit_scenario_decision','submit_employment_action','get_event_recap_facts',
        'configure_host_session','control_session','read_session_state','read_session_state_month','guard_bill_publication',
        'initialize_fresh_bill_schedule','capped_bill_schedule','edition_clothing_cost','valid_employment_document',
        'is_individual_player','guard_scenario_bill_collision','guard_scenario_edition_prices',
        'build_bill_calendar','credit_scheduled_paycheck','open_due_bill'}
    runtime = [f for f in reference['functions'] if f['name'] in runtime_names and f['signature']!='group_private.configure_host_session(boolean,integer,boolean)']
    def full_signature(f):
        return ('public.' if f['schema']=='public' else '') + f['signature']
    chunks.append('''-- Observed unchanged runtime identities plus literal corrected-definition predictions.
-- Never capture/bless arbitrary installed bodies. Canonical formatting needs rehearsal.
-- These observations do not supply the missing behavioral/publisher approval.
INSERT INTO cms_private.publication_runtime_contract(signature,definition_hash) VALUES\n''' + ',\n'.join("('"+full_signature(f)+"','"+(trigger_hash if f['name']=='manage_scheduled_scenario_progression' else f['definition_hash'])+"')" for f in runtime) + ';')
    chunks.append("INSERT INTO cms_private.publication_runtime_contract VALUES('public.individual_scenario_candidates(uuid,uuid,integer,boolean)','"+helper_hash+"');")
    chunks.append("INSERT INTO cms_private.publication_runtime_contract VALUES('public.publish_scenario_source_edition(jsonb)','"+publisher_hash+"');")
    chunks.append('''
-- 6. Additive guards only. Existing triggers, policies and grants remain intact.
CREATE TRIGGER cms_version_guard BEFORE INSERT OR UPDATE OR DELETE ON public.content_versions
FOR EACH ROW EXECUTE FUNCTION cms_private.version_guard();
DO $cms_content_guards$
DECLARE t text;
BEGIN
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','scenario_statistics','cac_support_effects','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'] LOOP
  EXECUTE format('CREATE TRIGGER cms_content_guard BEFORE INSERT OR UPDATE OR DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION cms_private.content_guard()',t);
 END LOOP;
END $cms_content_guards$;
CREATE TRIGGER publication_audit_immutable BEFORE UPDATE OR DELETE ON cms_private.publications
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE TRIGGER installation_audit_immutable BEFORE UPDATE OR DELETE ON cms_private.installations
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
''')
    chunks.append('-- Proposed compatibility patch; still unreachable behind the installation gate.\n' + '\n\n'.join(compatibility_statements))
    chunks.append('''
-- 7. Verify before COMMIT. This routine never submits a CMS or gameplay action.
CREATE FUNCTION cms_private.verify_installation() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE entry record; installed cms_private.installations; observed jsonb; t text;
BEGIN
 SELECT * INTO STRICT installed FROM cms_private.installations WHERE installation_id='cms-hosted-install-v1';
 FOR entry IN SELECT p.oid,p.proname,p.proowner,n.nspname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname IN('cms_private','source_refresh_private') OR (n.nspname='public' AND (p.proname LIKE 'cms_%' OR p.proname='individual_scenario_candidates')) LOOP
  IF pg_get_userbyid(entry.proowner)<>'postgres' OR has_function_privilege('anon',entry.oid,'EXECUTE')
    OR has_function_privilege('service_role',entry.oid,'EXECUTE')
    OR has_function_privilege('authenticated',entry.oid,'EXECUTE') IS DISTINCT FROM (entry.nspname='public' AND entry.proname LIKE 'cms_%') THEN
   RAISE EXCEPTION 'CMS-VERIFY-FUNCTION-ACCESS: %',entry.oid::regprocedure; END IF;
 END LOOP;
 FOR entry IN SELECT c.oid,c.relowner,c.relrowsecurity FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE n.nspname IN('cms_private','source_refresh_private') AND c.relkind='r' LOOP
  IF pg_get_userbyid(entry.relowner)<>'postgres' OR NOT entry.relrowsecurity
   OR has_table_privilege('anon',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
   OR has_table_privilege('authenticated',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
   OR has_table_privilege('service_role',entry.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') THEN
    RAISE EXCEPTION 'CMS-VERIFY-TABLE-ACCESS: %',entry.oid::regclass; END IF;
 END LOOP;
 IF has_schema_privilege('anon','cms_private','USAGE') OR has_schema_privilege('authenticated','cms_private','USAGE')
  OR has_schema_privilege('service_role','cms_private','USAGE')
  OR has_schema_privilege('anon','source_refresh_private','USAGE') OR has_schema_privilege('authenticated','source_refresh_private','USAGE')
  OR has_schema_privilege('service_role','source_refresh_private','USAGE') OR EXISTS(SELECT 1 FROM pg_policies WHERE schemaname IN('cms_private','source_refresh_private')) THEN
  RAISE EXCEPTION 'CMS-VERIFY-PRIVATE-SCHEMA: unexpected access or policy'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.publication_permits) OR EXISTS(SELECT 1 FROM cms_private.deleting) THEN
  RAISE EXCEPTION 'CMS-VERIFY-CAPABILITY: transient authorization rows are not empty'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.publication_runtime_contract WHERE to_regprocedure(signature) IS NULL
  OR md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash) THEN
  RAISE EXCEPTION 'CMS-VERIFY-RUNTIME: pinned runtime differs'; END IF;
 FOR entry IN SELECT key,value FROM jsonb_each(installed.installed_definitions) LOOP
  IF to_regprocedure(entry.key) IS NULL OR md5(pg_get_functiondef(to_regprocedure(entry.key))) IS DISTINCT FROM entry.value#>>'{}' THEN
   RAISE EXCEPTION 'CMS-VERIFY-DEFINITION: new routine drift for %',entry.key; END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_trigger WHERE tgname='cms_content_guard' AND NOT tgisinternal AND tgenabled='O')<>12
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='cms_version_guard' AND tgenabled='O')
  OR NOT EXISTS(SELECT 1 FROM pg_index WHERE indexrelid='public.content_versions_number_unique'::regclass AND indisunique AND indisvalid) THEN
  RAISE EXCEPTION 'CMS-VERIFY-GUARDS: guard or unique allocator index missing'; END IF;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','scenario_statistics','cac_support_effects','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'] LOOP
  IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid=to_regclass('public.'||t) AND tgname='cms_content_guard'
   AND tgfoid='cms_private.content_guard()'::regprocedure AND tgenabled='O') THEN
   RAISE EXCEPTION 'CMS-VERIFY-GUARDS: incorrect content guard for %',t; END IF;
 END LOOP;
 IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='cms_private' AND c.relkind='r')<>9
  OR (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='source_refresh_private' AND c.relkind='r')<>4
  OR EXISTS(SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace WHERE n.nspname='cms_private' AND NOT convalidated)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='cms_private.publications'::regclass AND tgname='publication_audit_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='cms_private.installations'::regclass AND tgname='installation_audit_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='source_refresh_freeze_version' AND tgenabled='O'
    AND tgfoid='source_refresh_private.freeze_published_version()'::regprocedure)
  OR NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='source_refresh_private.receipts'::regclass AND tgname='source_refresh_receipt_immutable' AND tgenabled='O'
    AND tgfoid='cms_private.immutable_publication()'::regprocedure) THEN
  RAISE EXCEPTION 'CMS-VERIFY-STRUCTURE: table, constraint or immutable audit guard mismatch'; END IF;
 observed:=cms_private.installation_snapshot();
 RETURN jsonb_build_object('installation',installed.installation_id,'runtime_hashes_match',true,
  'preservation_matches_install_time',observed=installed.preservation_snapshot,
  'note','Later gameplay/refresh writes can legitimately change this snapshot. Investigate differences; do not overwrite data. Allocation/publication behavior needs isolated tests.');
END $$;
REVOKE ALL ON FUNCTION cms_private.verify_installation() FROM PUBLIC,anon,authenticated,service_role;

DO $cms_verify_before_commit$
DECLARE before_state jsonb:=current_setting('cac.cms_installation_before')::jsonb; after_state jsonb; comparable jsonb; definitions jsonb; report jsonb;
BEGIN
 after_state:=cms_private.installation_snapshot();
 IF md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure)) IS DISTINCT FROM 'PUBLISHER_HASH' THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLISHER: exact proposed replacement does not match'; END IF;
 IF NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgrelid='public.content_versions'::regclass AND tgname='source_refresh_freeze_version'
  AND tgfoid='source_refresh_private.freeze_published_version()'::regprocedure AND tgenabled='O') THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLISHER: immutable publication guard missing'; END IF;
 comparable:=jsonb_set(after_state,ARRAY['routines','public.publish_scenario_source_edition(jsonb)','hash'],before_state#>ARRAY['routines','public.publish_scenario_source_edition(jsonb)','hash']);
 IF md5(pg_get_functiondef('public.manage_scheduled_scenario_progression()'::regprocedure)) IS DISTINCT FROM 'TRIGGER_HASH'
 OR md5(pg_get_functiondef('public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure)) IS DISTINCT FROM 'HELPER_HASH' THEN
  RAISE EXCEPTION 'CMS-INSTALL-ROUTING: committed correction definition mismatch'; END IF;
 comparable:=jsonb_set(comparable,ARRAY['routines','public.manage_scheduled_scenario_progression()','hash'],before_state#>ARRAY['routines','public.manage_scheduled_scenario_progression()','hash']);
 -- Only the new helper is absent from the pre-install public-routine inventory.
 comparable:=comparable #- ARRAY['routines','public.individual_scenario_candidates(uuid,uuid,integer,boolean)'];
 comparable:=jsonb_set(comparable,'{triggers}',(SELECT jsonb_agg(value ORDER BY ord) FROM jsonb_array_elements(comparable->'triggers') WITH ORDINALITY a(value,ord) WHERE value->>'name'<>'source_refresh_freeze_version'));
 IF comparable IS DISTINCT FROM before_state THEN
  RAISE EXCEPTION 'CMS-INSTALL-PRESERVATION: existing rows, functions, ACLs, policies, triggers, or schedules changed; transaction aborted'; END IF;
 SELECT jsonb_object_agg(CASE WHEN n.nspname='public' THEN 'public.'||p.oid::regprocedure::text ELSE p.oid::regprocedure::text END,md5(pg_get_functiondef(p.oid))) INTO definitions
 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
 WHERE n.nspname IN('cms_private','source_refresh_private') OR (n.nspname='public' AND (p.proname LIKE 'cms_%' OR p.proname='individual_scenario_candidates'));
 INSERT INTO cms_private.installations VALUES('cms-hosted-install-v1',clock_timestamp(),current_user,
  'uucneyuspeqpygiucfvr',after_state,before_state,
  jsonb_build_object('publisher_before','50aca7c8a1fc0f11ef05891c200d0373','publisher_after','PUBLISHER_HASH','routing_before','TRIGGER_BEFORE_HASH','routing_after','TRIGGER_HASH','eligibility_helper','HELPER_HASH','new_publication_guard','source_refresh_freeze_version'),definitions,'installed');
 report:=cms_private.verify_installation();
 IF (report->>'preservation_matches_install_time')::boolean IS NOT TRUE THEN
  RAISE EXCEPTION 'CMS-INSTALL-PRESERVATION: final check failed'; END IF;
 IF EXISTS(SELECT 1 FROM public.content_versions WHERE cms_managed)
  OR EXISTS(SELECT 1 FROM cms_private.workspaces) OR EXISTS(SELECT 1 FROM cms_private.publications) THEN
  RAISE EXCEPTION 'CMS-INSTALL-PUBLICATION: installation must not create drafts or publications'; END IF;
END $cms_verify_before_commit$;
NOTIFY pgrst,'reload schema';
COMMIT;

-- Owner-only post-install SQL. These SELECTs are reached only after a successful
-- future approved installation. No CMS/publication/gameplay write is invoked.
SELECT installation_id,installed_at,discovery_project,status FROM cms_private.installations;
SELECT cms_private.verify_installation();
'''.replace('PUBLISHER_HASH', publisher_hash).replace('TRIGGER_BEFORE_HASH', old_trigger['definition_hash']).replace('TRIGGER_HASH', trigger_hash).replace('HELPER_HASH', helper_hash))
    return '\n\n'.join(chunks) + '\n'


if __name__ == '__main__':
    output = build()
    if '--check' in sys.argv:
        if not TARGET.exists() or TARGET.read_text() != output:
            sys.exit('Installer differs from its reviewed source renderer; rebuild and review the diff.')
        print('PASS: standalone SQL matches resolved CMS definitions and discovery reference.')
    else:
        TARGET.write_text(output)
        print(f'Wrote {TARGET.relative_to(ROOT)} ({len(output.splitlines())} lines). BLOCKED candidate only.')
