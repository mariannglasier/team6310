"""Synthetic preservation baseline from repository DDL and captured catalog shape.
No hosted connection; no claim that reconstructed function bodies equal deployment.
"""
import json
import hashlib
from pathlib import Path
import re
import sqlparse
from psycopg import sql

ROOT=Path(__file__).resolve().parents[1]
REF=json.loads((ROOT/'docs/sql/cms_hosted_reference_20261125.json').read_text())


def clean(s):
    return re.sub(r'\A(?:\s|--[^\n]*(?:\n|$)|/\*.*?\*/)*','',s,flags=re.S)


def bootstrap(c):
    for role in ['anon','authenticated','service_role','authenticator','supabase_admin','supabase_auth_admin','dashboard_user']:
        if not c.execute('SELECT 1 FROM pg_roles WHERE rolname=%s',(role,)).fetchone():
            c.execute(sql.SQL('CREATE ROLE {} {}').format(sql.Identifier(role),sql.SQL('LOGIN NOINHERIT' if role in ('authenticator','supabase_auth_admin') else 'NOLOGIN')))
    c.execute('GRANT anon,authenticated,service_role TO authenticator; ALTER ROLE service_role BYPASSRLS')
    for schema in ['auth','group_private','supabase_migrations','storage','extensions','graphql','graphql_public','realtime','cron']:
        c.execute(sql.SQL('CREATE SCHEMA IF NOT EXISTS {}').format(sql.Identifier(schema)))
    c.execute('CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions')
    if not c.execute("SELECT to_regclass('auth.users')").fetchone()[0]:
        c.execute('CREATE TABLE auth.users(id uuid PRIMARY KEY,email text,is_anonymous boolean DEFAULT false,banned_until timestamptz,deleted_at timestamptz,email_confirmed_at timestamptz,created_at timestamptz DEFAULT now(),raw_app_meta_data jsonb DEFAULT \'{}\')')
    c.execute("""CREATE OR REPLACE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claims',true),'')::jsonb,'{}') $$;
 CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claim.sub',true),''),auth.jwt()->>'sub')::uuid $$;
 CREATE OR REPLACE FUNCTION auth.role() RETURNS text LANGUAGE sql STABLE AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claim.role',true),''),auth.jwt()->>'role') $$;
 GRANT USAGE ON SCHEMA public,auth TO anon,authenticated,service_role;
 -- Repository grant from 20261109151703_group_join_codes.sql:4.
 GRANT USAGE ON SCHEMA group_private TO authenticated;
 SET check_function_bodies=off;""")
    for table in dict.fromkeys(x['table'] for x in REF['columns']):
        cols=[]
        for column in [x for x in REF['columns'] if x['table']==table]:
            text=sql.Identifier(column['name']).as_string(c)+' '+column['type']
            if column['generated']:text+=' GENERATED ALWAYS AS ('+column['default']+') STORED'
            elif column['default']:text+=' DEFAULT '+column['default']
            if column['not_null']:text+=' NOT NULL'
            cols.append(text)
        c.execute('CREATE TABLE '+table+'('+','.join(cols)+')')
        c.execute('ALTER TABLE '+table+' ENABLE ROW LEVEL SECURITY')
        if '.' not in table:c.execute('GRANT ALL ON '+table+' TO anon,authenticated,service_role')
    c.execute('CREATE TABLE supabase_migrations.schema_migrations(version text PRIMARY KEY,statements text[],name text,idempotency_key text UNIQUE)')
    snapshot=json.loads((ROOT/'supabase/tests/fixtures/staff-authorization-baseline.json').read_text())
    for function in snapshot['functions']:c.execute(function['ddl'])
    applied=[]
    for path in sorted((ROOT/'supabase/migrations').glob('*.sql')):
        if '_cms_' in path.name or path.name.startswith(('20261125','20261126','20261127','20261201000000','20261202','20261203000000','20261203000100','20261203000200','20261203000300','20261204000000','20261204000100','20261204000200','20261204000300','20261204000400','20261204000500','20261204000600','20261205000000','20261205000100')):continue
        for statement in sqlparse.split(path.read_text()):
            statement=clean(statement)
            if re.match(r'CREATE (OR REPLACE )?FUNCTION ',statement,re.I):
                c.execute(re.sub(r'^CREATE (OR REPLACE )?FUNCTION ','CREATE OR REPLACE FUNCTION ',statement,flags=re.I))
            elif re.match('ALTER FUNCTION .* RENAME TO ',statement,re.I):
                m=re.match(r'ALTER FUNCTION (.*?) RENAME TO (\w+);',statement,re.I|re.S)
                definition=c.execute('SELECT pg_get_functiondef(%s::regprocedure)',(m[1],)).fetchone()[0]
                original=re.search(r'FUNCTION ([\w.]+)',definition)[1]
                c.execute(definition.replace(original,original.rsplit('.',1)[0]+'.'+m[2],1))
            elif statement.upper().startswith('DO ') and 'pg_get_functiondef' in statement and not statement.startswith('DO $preflight$'):
                try:
                    with c.transaction():c.execute(statement)
                except Exception as e:
                    raise RuntimeError(f'Baseline function patch {path.name}: {e}') from e
        applied.append(path.name)
    # The deployed-only D019 publisher definition is captured evidence, not main.
    publisher=json.loads((ROOT/'docs/sql/hosted_publisher_reference_20261125.json').read_text())
    c.execute(publisher['definition'])
    for constraint in sorted(REF['constraints'],key=lambda x:x['type']=='f'):
        c.execute(sql.SQL('ALTER TABLE {} ADD CONSTRAINT {} ').format(sql.Identifier(*constraint['table'].split('.')),sql.Identifier(constraint['name'])).as_string(c)+constraint['definition']) if not (constraint['table']=='supabase_migrations.schema_migrations') else None
    for index in REF['indexes']:
        if not c.execute('SELECT 1 FROM pg_indexes WHERE schemaname=%s AND indexname=%s',(index['schema'],index['name'])).fetchone():c.execute(index['definition'])
    for trigger in REF['triggers']:c.execute(trigger['definition'])
    for p in REF['policies']:
        definition='CREATE POLICY '+sql.Identifier(p['policyname']).as_string(c)+' ON '+p['schemaname']+'.'+p['tablename']+' AS '+p['permissive']+' FOR '+p['cmd']+' TO '+','.join(p['roles'])
        if p['qual']:definition+=' USING ('+p['qual']+')'
        if p['with_check']:definition+=' WITH CHECK ('+p['with_check']+')'
        c.execute(definition)
    # Reconstruct the original table write boundary, rather than granting clients
    # blanket DML and relying on RLS to turn forbidden writes into empty updates.
    replay_table_acl(c)
    # Restore each captured function ACL exactly; no client receives helper access.
    for f in REF['functions']:
        signature=('public.' if f['schema']=='public' else '')+f['signature']
        exists=c.execute('SELECT to_regprocedure(%s)',(signature,)).fetchone()[0]
        if not exists:raise RuntimeError('Missing repository baseline definition: '+signature)
        c.execute('REVOKE ALL ON FUNCTION '+signature+' FROM PUBLIC,anon,authenticated,service_role')
        for role,priv in re.findall(r'(\w*)=([X*]+)/',f['acl'] or ''):
            if role and not c.execute('SELECT 1 FROM pg_roles WHERE rolname=%s',(role,)).fetchone():c.execute('CREATE ROLE '+role)
            c.execute('GRANT EXECUTE ON FUNCTION '+signature+' TO '+(role or 'PUBLIC')+(' WITH GRANT OPTION' if '*' in priv else ''))
    restore_hosted_group_definition_bytes(c)
    codes={'r':'SELECT','a':'INSERT','w':'UPDATE','d':'DELETE','D':'TRUNCATE','x':'REFERENCES','t':'TRIGGER','m':'MAINTAIN','X':'EXECUTE','U':'USAGE'}
    for default in REF['defaults']:
        kind={'r':'TABLES','f':'FUNCTIONS','S':'SEQUENCES'}[default['kind']]
        for role,privileges in re.findall(r'(\w*)=([A-Za-z*]+)/',default['acl']):
            for privilege in re.findall(r'[A-Za-z]\*?',privileges):
                c.execute('ALTER DEFAULT PRIVILEGES FOR ROLE '+default['owner']+' IN SCHEMA '+default['schema']+' GRANT '+codes[privilege[0]]+' ON '+kind+' TO '+(role or 'PUBLIC')+(' WITH GRANT OPTION' if privilege.endswith('*') else ''))
    c.execute('SET check_function_bodies=on')
    return applied


def restore_hosted_group_definition_bytes(c):
    """Owned fixture only: retain captured CRLF bytes, never bless new hashes.

    Repository reconstruction normalizes newlines. Assert complete normalized
    definition equality and the original approved hash before restoring bytes.
    This cannot accommodate an actual semantic or authorization difference.
    """
    if not c.execute("SELECT current_setting('cac.fixture_id',true)").fetchone()[0]:
        raise RuntimeError('Owned native fixture required')
    capture=json.loads((ROOT/'supabase/tests/fixtures/hosted-group-runtime-20261126.json').read_text())
    assert capture['project_ref']=='uucneyuspeqpygiucfvr' and len(capture['functions'])==7
    for function in capture['functions']:
        signature=function['signature']
        reference=next(f for f in REF['functions'] if f['schema']=='group_private' and f['signature'].replace('public.','')==function['signature'].replace('public.',''))
        assert hashlib.md5(function['definition'].encode()).hexdigest()==function['definition_hash']==reference['definition_hash'],signature
        actual=c.execute('SELECT pg_get_functiondef(%s::regprocedure),pg_get_userbyid(proowner),proacl::text,prosecdef,proconfig,provolatile,prokind FROM pg_proc WHERE oid=%s::regprocedure',(signature,signature)).fetchone()
        assert actual[0].replace('\r\n','\n')==function['definition'].replace('\r\n','\n'),signature+' has changes beyond line endings'
        assert actual[1:]==(function['owner'],function['acl'],function['security_definer'],function['proconfig'],function['provolatile'],function['prokind']),signature+' permissions/attributes differ'
        c.execute(function['definition'])
        assert c.execute('SELECT md5(pg_get_functiondef(%s::regprocedure))',(signature,)).fetchone()[0]==reference['definition_hash'],signature


def replay_table_acl(c):
    boundary=ROOT/'supabase/migrations/20261027064141_restrict_game_state_and_expose_only_published_simulation_content.sql'
    for raw in sqlparse.split(boundary.read_text()):
        statement=clean(raw)
        if statement.startswith('DO '):c.execute(statement)
    for path in sorted((ROOT/'supabase/migrations').glob('*.sql')):
        if '_cms_' in path.name or path.name.startswith(('20261125','20261126','20261127','20261201000000','20261202','20261203000000','20261203000100','20261203000200','20261203000300','20261204000000','20261204000100','20261204000200','20261204000300','20261204000400','20261204000500','20261204000600','20261205000000','20261205000100')):continue
        for raw in sqlparse.split(path.read_text()):
            statement=clean(raw)
            if re.match(r'^(GRANT|REVOKE) (ALL|SELECT|INSERT|UPDATE|DELETE)\b',statement,re.I) and not re.search(r'\b(FUNCTION|SCHEMA|SEQUENCE|DEFAULT PRIVILEGES)\b',statement,re.I):
                c.execute(statement)


def seed(c):
    """Fourteen synthetic editions; no repository/hosted migration history claimed."""
    c.execute("INSERT INTO public.categories(name) VALUES('Employment'),('Housing'),('Food'),('Health'),('Transportation'),('Utilities')")
    fixture=(ROOT/'supabase/tests/fixtures/native_pre_cms_seed.sql').read_text()
    # This is pre-CMS bootstrap into a new empty cluster, never an upgrade path.
    fixture=fixture.replace("VALUES(v,1,'draft'", "VALUES(v,(SELECT coalesce(max(version_number),0)+1 FROM public.content_versions),'draft'")
    fixture=fixture.replace(" FOR i IN 1..31 LOOP", " INSERT INTO public.personas(version_id,name,description,general_starting_balance,weekly_income,has_english_skills,has_computer_skills) VALUES(v,'Second household','Synthetic second household',100,0,false,false);\n FOR i IN 1..31 LOOP")
    fixture=fixture.replace(" UPDATE public.content_versions SET status='published'", " INSERT INTO public.scenario_edition_prices(version_id,clothing_cost,source_snapshot) VALUES(v,60,'{}');\n INSERT INTO public.persona_expenses(persona_id,version_id,name,amount,first_due_day,late_fee_amount) SELECT persona_id,version_id,'Preserved pre-CMS obligation',20,6,3 FROM public.personas WHERE version_id=v;\n UPDATE public.content_versions SET status='published'")
    c.execute(fixture)
    versions=[str(c.execute('SELECT pg_temp.publication_source()').fetchone()[0]) for _ in range(14)]
    return versions


def install_forward(c):
    files=sorted((ROOT/'supabase/migrations').glob('*_cms_*.sql'))+[ROOT/'supabase/migrations/20261125211451_individual_publication_routing.sql',ROOT/'supabase/migrations/20261126045554_shared_content_copy.sql',ROOT/'supabase/migrations/20261126051857_numerical_maintenance_publication.sql',ROOT/'supabase/migrations/20261126204049_numerical_staff_management.sql',ROOT/'supabase/migrations/20261127194223_numerical_review_read_models.sql',ROOT/'supabase/migrations/20261127204531_numerical_source_evidence.sql',ROOT/'supabase/migrations/20261202170000_reuse_publication_review_routes.sql',ROOT/'supabase/migrations/20261202180000_use_configured_bill_schedule_and_optional_facts.sql']
    for path in files:
        try:c.execute(path.read_text())
        except Exception as e:raise RuntimeError('Native forward reference '+path.name+': '+str(e)) from e
    return [p.name for p in files]
