"""Disposable-only installer-body/rollback rehearsal; production gate stays intact.

The unedited installer is tested separately and must reject this synthetic target.
This does NOT establish that captured hosted preconditions pass. The body exercise
replaces only the release/precondition prefix in memory with a fixture identity
assertion. No release artifact or approved fingerprint is regenerated.
"""
import hashlib
import json
import re
from pathlib import Path
import subprocess

from native_numerical_installation import rehearse_stages, verify_destination_eligibility, verify_staff_workflow

ROOT = Path(__file__).resolve().parents[1]
GATE_SHA = '7b87d46793b1789d8ff713eec72c8465ef204197c52f5bb9d9356cc6674e30b5'


def graph(c):
    result = {}
    for schema, table in c.execute("SELECT schemaname,tablename FROM pg_tables WHERE schemaname IN ('public','group_private','supabase_migrations') ORDER BY 1,2"):
        from psycopg import sql
        query = sql.SQL("SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),'[]') FROM {}.{} t").format(sql.Identifier(schema),sql.Identifier(table))
        result[schema+'.'+table] = c.execute(query).fetchone()[0]
    return result


def run(cluster, services):
    import psycopg
    artifact = (ROOT/'docs/sql/install_cms_on_existing_database.sql').read_text()
    gate = re.search(r'DO \$cms_publisher_compatibility_gate\$.*?END \$cms_publisher_compatibility_gate\$;', artifact,re.S).group()
    assert hashlib.sha256(gate.encode()).hexdigest() == GATE_SHA
    results = []
    seed_runtime_preservation(cluster, services)
    with cluster.connect() as c:
        before = graph(c)
        recovery_before = recovery_state(c)
        try:
            c.execute(artifact)
            raise AssertionError('Unedited candidate unexpectedly installed')
        except psycopg.Error as e:
            c.execute('ROLLBACK')
            results.append({'test':'unedited candidate rejects synthetic target','sqlstate':e.sqlstate,'message':e.diag.message_primary})
        assert graph(c) == before
        try:
            c.execute('BEGIN; '+gate)
        except psycopg.Error as e:
            c.execute('ROLLBACK')
            assert e.sqlstate == '0A000'
        else:
            raise AssertionError('Unconditional release gate did not reject')
        assert graph(c) == before
        assert c.execute("SELECT to_regnamespace('cms_private')").fetchone()[0] is None
        results.append({'test':'exact release gate rollback','passed':True})
        # A complete restoreable database archive, including real Auth metadata.
        dump = cluster.root/'before-installer.dump'
        env = cluster.environment
        subprocess.run(['/usr/lib/postgresql/17/bin/pg_dump','-h',str(cluster.socket),'-p',str(cluster.port),'-U','postgres','-d','postgres','-Fc','-f',str(dump)],env=env,check=True,capture_output=True)
        dump.chmod(0o600)
        tail = artifact.split('END $cms_publisher_compatibility_gate$;',1)[1]
        prefix = "BEGIN; SET LOCAL search_path=pg_catalog,public; DO $fixture$ BEGIN IF current_setting('cac.fixture_id') <> '"+cluster.marker+"' THEN RAISE EXCEPTION 'Owned fixture required'; END IF; END $fixture$;\n"
        body = prefix+tail
        # First prove full DDL rollback at an injected failure immediately before
        # receipt/verification. The second attempt exercises unmodified checks.
        failed = body.replace('DO $cms_verify_before_commit$', "DO $injected$ BEGIN RAISE EXCEPTION 'native injected install failure'; END $injected$;\nDO $cms_verify_before_commit$",1)
        for label, script in [('injected rollback',failed),('complete candidate body',body)]:
            try:
                c.execute(script)
            except psycopg.Error as e:
                c.execute('ROLLBACK')
                assert graph(c) == before
                assert c.execute("SELECT to_regnamespace('cms_private')").fetchone()[0] is None
                results.append({'test':label,'passed':label=='injected rollback' and 'native injected' in e.diag.message_primary,'sqlstate':e.sqlstate,'message':e.diag.message_primary})
            else:
                assert label == 'complete candidate body'
                report = c.execute('SELECT cms_private.verify_installation()').fetchone()[0]
                assert report['runtime_hashes_match'] and report['preservation_matches_install_time']
                results.append({'test':label,'passed':True,'verification':report})
        results.extend(rehearse_stages(c))
        verify_staff_workflow(c)
        results.append({'test':'staged staff, unauthorized roles, CMS publication and numerical evidence; reverted fixture writes','passed':True})
        verify_destination_eligibility(c)
        results.append({'test':'wording-independent numerical connections, tax exclusion, and one calculation per field','passed':True})
        # Restore the pre-install archive into another NEW empty database. Never
        # clean/overwrite a database or use an external connection string.
        # pg_cron must be restored into its configured database (postgres).
        # Use an entirely separate cluster, rather than dropping/recreating one.
        from isolated_native import NativeCluster
        from psycopg import sql
        with NativeCluster(cluster.distribution, create_extensions=False) as restored:
            with restored.connect() as target:
                for name,login,inherit,bypass in c.execute("SELECT rolname,rolcanlogin,rolinherit,rolbypassrls FROM pg_roles WHERE rolname NOT LIKE 'pg_%' AND rolname <> 'postgres'"):
                    target.execute(sql.SQL('CREATE ROLE {} ').format(sql.Identifier(name)).as_string(target)+('LOGIN' if login else 'NOLOGIN')+' '+('INHERIT' if inherit else 'NOINHERIT')+' '+('BYPASSRLS' if bypass else 'NOBYPASSRLS'))
                for role,member in c.execute('SELECT r.rolname,m.rolname FROM pg_auth_members a JOIN pg_roles r ON r.oid=a.roleid JOIN pg_roles m ON m.oid=a.member'):
                    target.execute(sql.SQL('GRANT {} TO {}').format(sql.Identifier(role),sql.Identifier(member)))
            outcome=subprocess.run(['/usr/lib/postgresql/17/bin/pg_restore','-h',str(restored.socket),'-p',str(restored.port),'-U','postgres','-d','postgres','--exit-on-error',str(dump)],env=env,capture_output=True,text=True)
            if outcome.returncode:raise RuntimeError('Isolated archive restoration failed: '+outcome.stderr)
            with restored.connect() as target:
                assert graph(target) == before
                assert recovery_state(target) == recovery_before
        results.append({'test':'archive restored into separate empty cluster; application/Auth data, functions, owners, effective function ACLs, constraints and triggers identical','passed':True})
    path=cluster.root/'installer-results.json';path.write_text(json.dumps(results,indent=2,default=str));path.chmod(0o600)
    for result in results:print(json.dumps(result),flush=True)
    return results


def recovery_state(c):
    """Catalog and Auth preservation, independent of internal OIDs/ACL order."""
    from psycopg import sql
    auth={}
    for (table,) in c.execute("SELECT tablename FROM pg_tables WHERE schemaname='auth' ORDER BY tablename"):
        auth[table]=c.execute(sql.SQL("SELECT md5(coalesce(jsonb_agg(to_jsonb(t) ORDER BY to_jsonb(t)::text),'[]')::text) FROM auth.{} t").format(sql.Identifier(table))).fetchone()[0]
    definitions=c.execute("""SELECT n.nspname,p.oid::regprocedure::text,md5(pg_get_functiondef(p.oid)),pg_get_userbyid(p.proowner),
      (SELECT jsonb_agg(jsonb_build_array(coalesce(r.rolname,'PUBLIC'),a.privilege_type,a.is_grantable) ORDER BY coalesce(r.rolname,'PUBLIC'),a.privilege_type,a.is_grantable)
       FROM aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a LEFT JOIN pg_roles r ON r.oid=a.grantee)
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN('public','auth','group_private') AND p.prokind IN('f','p') ORDER BY 1,2""").fetchall()
    constraints=c.execute("SELECT conrelid::regclass::text,conname,pg_get_constraintdef(oid),convalidated FROM pg_constraint WHERE connamespace IN(SELECT oid FROM pg_namespace WHERE nspname IN('public','auth','group_private')) ORDER BY 1,2").fetchall()
    triggers=c.execute("SELECT tgrelid::regclass::text,tgname,pg_get_triggerdef(t.oid),tgenabled FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN('public','auth','group_private') AND NOT tgisinternal ORDER BY 1,2").fetchall()
    return {'auth_fingerprints':auth,'functions_and_effective_acls':definitions,'constraints':constraints,'triggers':triggers}


def seed_runtime_preservation(cluster,services):
    """Build genuine pre-CMS run history and unpaid bills through native APIs."""
    from native_release_cases import Api
    import uuid
    api=Api(cluster,services)
    actor=api.actor()
    with cluster.connect() as c:
        c.execute("NOTIFY pgrst,'reload schema'")
        version=c.execute("SELECT version_id FROM content_versions ORDER BY version_number DESC LIMIT 1").fetchone()[0]
        persona=c.execute('SELECT persona_id FROM personas WHERE version_id=%s ORDER BY name LIMIT 1',(version,)).fetchone()[0]
        jobs=[str(r[0]) for r in c.execute('SELECT job_id FROM jobs WHERE version_id=%s ORDER BY title',(version,))]
    import time
    for _ in range(100):
        if '/rpc/start_individual_playthrough' in api.request('/rest/v1/',actor=actor).get('paths',{}):break
        time.sleep(.1)
    else:raise AssertionError('PostgREST did not reload pre-CMS schema')
    historical=api.rpc('start_individual_playthrough',{'p_persona_id':str(persona)},actor)
    for _ in range(160):
        snapshot=api.rpc('get_bill_snapshot',{'p_run_id':historical},actor)
        row=snapshot['run'];stage=row['employment_state']['stage']
        if stage=='complete':break
        if stage=='uninitialized':action={'type':'initialize'}
        elif stage in ('board','reapply'):action={'type':'apply','jobId':jobs[stage=='reapply']}
        elif stage=='interview':action={'type':'interview','choice':'current' if row['current_day']==2 else 'purchase'}
        else:
            if stage=='day':
                for bill in snapshot['bills']:
                    if bill['due_day']==row['current_day'] and not bill['ignored_at'] and not bill['paid_at']:
                        api.rpc('ignore_bill',{'p_run_id':historical,'p_occurrence_id':bill['playthrough_expense_id']},actor)
                if row['current_scenario_id']:
                    choice=api.request('/rest/v1/choices?select=choice_id&scenario_id=eq.'+row['current_scenario_id'],actor=actor)[0]['choice_id']
                    api.rpc('submit_scenario_decision',{'p_run_id':historical,'p_scenario_id':row['current_scenario_id'],'p_choice_id':choice},actor)
            action={'type':'continue'}
        row=api.rpc('get_bill_snapshot',{'p_run_id':historical},actor)['run']
        api.rpc('submit_employment_action',{'p_run_id':historical,'p_request_id':str(uuid.uuid4()),'p_revision':row['employment_state']['revision'],'p_action':action},actor)
    else:raise AssertionError('Pre-install historical run did not complete')
    assert snapshot['run']['status']=='completed'
    assert any(b['ignored_at'] and not b['paid_at'] for b in snapshot['bills'])
    active=api.rpc('start_individual_playthrough',{'p_persona_id':str(persona)},actor)
    assert active!=historical
    host=api.actor();member=api.actor()
    session=api.rpc('configure_host_group_session',{'p_create':True,'p_decision_duration_seconds':120,'p_cac_support_enabled':False},host)
    api.rpc('join_group_session',{'p_code':session['joinCode']},member)
    api.rpc('update_group_participant_setup',{'p_session_id':session['sessionId'],'p_persona_id':str(persona),'p_ready':True},member)
    print('Pre-install representative runtime: completed and active runs, actual responses, unpaid obligations, group and Auth relationships',flush=True)
