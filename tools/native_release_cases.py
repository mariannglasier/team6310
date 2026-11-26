"""Native, Auth-issued HTTP cases. All mutations stay inside the owned fixture."""
from concurrent.futures import ThreadPoolExecutor
import json
import time
import uuid
import requests
from psycopg.types.json import Jsonb


class Api:
    def __init__(self,cluster,services):
        self.cluster=cluster;self.services=services;self.session=requests.Session();self.session.trust_env=False
        self.results=[]

    def request(self,path,body=None,actor=None,method=None,allow=(200,201,204)):
        assert path.startswith('/') and not path.startswith('//')
        headers={'apikey':self.services.anon}
        if actor:headers['Authorization']='Bearer '+actor['access_token']
        r=self.session.request(method or ('POST' if body is not None else 'GET'),self.services.api+path,json=body,headers=headers,timeout=30,allow_redirects=False)
        value=r.json() if r.content else None
        if r.status_code not in allow:
            message=value.get('message',value.get('msg','')) if isinstance(value,dict) else ''
            raise AssertionError(f'{path.split("?")[0]} HTTP {r.status_code}: {message}')
        return value

    def rpc(self,name,body,actor=None,denied=False):
        return self.request('/rest/v1/rpc/'+name,body,actor,allow=(400,401,403,404,409,500) if denied else (200,))

    def actor(self,staff=False):
        body={'email':str(uuid.uuid4())+'@example.invalid','password':str(uuid.uuid4())+'Aa!'} if staff else {}
        actor=self.request('/auth/v1/signup',body);actor['id']=actor['user']['id']
        assert actor['user']['is_anonymous'] is (not staff)
        return actor

    def staff(self):
        actor=self.actor(True)
        with self.cluster.connect() as c:c.execute('INSERT INTO public.cac_staff(user_id,active) VALUES(%s,true)',(actor['id'],))
        assert self.rpc('is_cac_staff',{},actor) is True
        return actor

    def publish(self,version,actor):
        report=self.rpc('cms_publication_preflight',{'p_version':version},actor)
        assert report['can_publish'],[(r['code'],r['message']) for r in report['findings'] if r['severity']=='blocker']
        args={'p_version':version,'p_revision':report['revision'],'p_request':str(uuid.uuid4()),'p_validator':report['validator'],'p_heads':report['heads']}
        return self.rpc('cms_publish_draft',args,actor)

    def draft(self,staff,source=None,name='Native API immutable fixture'):
        if source is None:
            with self.cluster.connect() as c:source=c.execute("SELECT cms_private.publication_heads()->>'individual'").fetchone()[0]
        return self.rpc('cms_create_draft',{'p_source':source,'p_name':name,'p_request':str(uuid.uuid4())},staff)

    def check(self,label,fn):
        fn();self.results.append(label);print('PASS native:',label,flush=True)


def basic_api(api):
    staff=api.staff();outsider=api.actor(True);anonymous=api.actor()
    draft=api.draft(staff);bundle=api.rpc('cms_read_draft',{'p_version':draft},staff)
    for actor in (outsider,anonymous,None):
        denied=api.rpc('cms_read_draft',{'p_version':draft},actor,True)
        assert denied['code']=='42501'
    first=api.publish(draft,staff)
    assert first['version_id']==draft
    api.request('/rest/v1/personas?version_id=eq.'+draft,actor=anonymous)
    with api.cluster.connect() as c:
        assert c.execute('SELECT status FROM public.content_versions WHERE version_id=%s',(draft,)).fetchone()[0]=='published'
        assert c.execute('SELECT count(*) FROM cms_private.publication_permits').fetchone()[0]==0
    api.staff_actor=staff;api.default_version=draft;api.anonymous=anonymous


def concurrent_requests(api, version, requests_to_run, allocation=False):
    """Prove both HTTP transactions are blocked in distinct native backends."""
    with api.cluster.connect(autocommit=False) as blocker:
        if allocation:blocker.execute('SELECT pg_advisory_xact_lock(6310,1115)')
        else:blocker.execute('SELECT 1 FROM cms_private.workspaces WHERE version_id=%s FOR UPDATE',(version,))
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures=[pool.submit(fn) for fn in requests_to_run]
            deadline=time.monotonic()+8
            waiting=[]
            while time.monotonic()<deadline:
                with api.cluster.connect() as observer:
                    waiting=observer.execute("SELECT pid FROM pg_stat_activity WHERE wait_event_type='Lock' AND usename='authenticator'").fetchall()
                if len(waiting)>=2:break
                time.sleep(.04)
            assert len(waiting)>=2,'HTTP requests did not overlap in separate blocked backends'
            blocker.commit()
            return [f.result(timeout=20) for f in futures]


def concurrency(api):
    staff=api.staff_actor;version=api.draft(staff)
    content=api.rpc('cms_read_draft',{'p_version':version},staff)
    job=content['jobs'][0];scenario=content['scenarios'][0]
    job_args={'p_version':version,'p_revision':0,'p_request':str(uuid.uuid4()),'p_job':job['job_id'],'p_fields':{'description':'Native concurrent job edit'}}
    scenario_args={'p_version':version,'p_revision':0,'p_request':str(uuid.uuid4()),'p_scenario':scenario['scenario_id'],'p_title':scenario['title'],'p_description':'Native concurrent scenario edit','p_category':scenario['category_id'],'p_persona':scenario['persona_intent']}
    results=concurrent_requests(api,version,[lambda:api.request('/rest/v1/rpc/cms_save_job',job_args,staff,allow=(200,409,500)),lambda:api.request('/rest/v1/rpc/cms_save_scenario',scenario_args,staff,allow=(200,409,500))])
    assert sum(r.get('code')=='40001' for r in results)==1,results
    assert sum('revision' in r for r in results)==1,results
    assert api.rpc('cms_read_draft',{'p_version':version},staff)['workspace']['revision']==1
    ids=concurrent_requests(api,None,[lambda:api.draft(staff),lambda:api.draft(staff)],True)
    assert len(set(ids))==2
    with api.cluster.connect() as c:
        assert c.execute('SELECT count(DISTINCT version_number) FROM content_versions WHERE version_id=ANY(%s::uuid[])',(ids,)).fetchone()[0]==2
    api.check('two physical HTTP/SQL sessions: shared revision race and distinct concurrent edition allocation',lambda:None)


def association_identity(api,staff,version,job):
    rows=api.rpc('cms_numerical_associations',{'p_version':version},staff)['associations']
    existing=next((a for a in rows if a['table_name']=='jobs' and a['row_id']==job and a['column_name']=='median_hourly_wage'),None)
    return (existing['association_id'],existing['source_id']) if existing else (str(uuid.uuid4()),str(uuid.uuid4()))


def publication_races(api):
    staff=api.staff_actor;associated=api.draft(staff)
    content=api.rpc('cms_read_draft',{'p_version':associated},staff);job=content['jobs'][0]
    association,source_id=association_identity(api,staff,associated,job['job_id'])
    definition={'contract':'numerical-provider-v1','kind':'wage','soc':job['soc_code'],'area':job['area_code']}
    api.rpc('cms_confirm_numerical_association',{'p_version':associated,'p_revision':0,'p_association':association,'p_table':'jobs','p_row':job['job_id'],'p_column':'median_hourly_wage','p_source':source_id,'p_definition':definition},staff)
    api.publish(associated,staff)
    service={'access_token':api.services.service}
    state=api.rpc('numerical_refresh_state',{},service)
    payload={'contract':'cms-numerical-v1','request_id':str(uuid.uuid4()),'source_version':associated,'association_revision':state['association_revision'],'observations':[{'source_id':source_id,'observation_id':str(uuid.uuid4()),'value_cents':1500,'provenance':{'period':'2026','association_definition':definition}}]}
    competing=api.draft(staff);report=api.rpc('cms_publication_preflight',{'p_version':competing},staff)
    args={'p_version':competing,'p_revision':report['revision'],'p_request':str(uuid.uuid4()),'p_validator':report['validator'],'p_heads':report['heads']}
    with api.cluster.connect() as c:before=c.execute("SELECT count(*) FROM content_versions WHERE status='published'").fetchone()[0]
    results=concurrent_requests(api,None,[lambda:api.request('/rest/v1/rpc/cms_publish_draft',args,staff,allow=(200,409,500)),lambda:api.request('/rest/v1/rpc/publish_scenario_source_edition',{'p_catalog':payload},service,allow=(200,409,500))],True)
    failures=[r for r in results if isinstance(r,dict) and 'code' in r]
    assert len(failures)==1 and failures[0]['code']=='40001',results
    with api.cluster.connect() as c:
        assert c.execute("SELECT count(*) FROM content_versions WHERE status='published'").fetchone()[0]==before+1
        assert c.execute('SELECT count(*) FROM cms_private.maintenance_capabilities').fetchone()[0]==0
        assert c.execute('SELECT count(*) FROM cms_private.publication_permits').fetchone()[0]==0
    api.check('simultaneous CMS/maintenance publication: one commit, stale competitor rejected',lambda:None)
    # Force a fresh delta on the new head and prove a real HTTP retry, then a
    # retry after another staff publication, never replays financial effects.
    state=api.rpc('numerical_refresh_state',{},service);payload.update(request_id=str(uuid.uuid4()),source_version=state['source_version'],association_revision=state['association_revision'])
    payload['observations'][0].update(observation_id=str(uuid.uuid4()),value_cents=1600)
    published=api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service)
    assert api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service)==published
    intervening=api.draft(staff);api.publish(intervening,staff)
    assert api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service)==published
    altered={**payload,'observations':[]}
    assert 'identity reused' in api.rpc('publish_scenario_source_edition',{'p_catalog':altered},service,True)['message']
    assert 'contract required' in api.rpc('publish_scenario_source_edition',{'p_catalog':{'cards':[]}},service,True)['message']
    api.check('native HTTP exact retries, intervening publication, conflicting identity and legacy-catalog denial',lambda:None)


def gameplay(api):
    staff=api.staff_actor;version=api.draft(staff)
    def read():return api.rpc('cms_read_draft',{'p_version':version},staff)
    for job in read()['jobs']:
        api.rpc('cms_save_job',{'p_version':version,'p_revision':read()['workspace']['revision'],'p_request':str(uuid.uuid4()),'p_job':job['job_id'],'p_fields':{'median_hourly_wage':'15.00','hours_per_week':'40.00'}},staff)
    persona=read()['personas'][0]
    api.rpc('cms_save_persona_bundle',{'p_version':version,'p_revision':read()['workspace']['revision'],'p_request':str(uuid.uuid4()),'p_persona':persona['persona_id'],'p_fields':{'general_starting_balance':'10000.00'},'p_expenses':[{'expense_id':None,'client_key':'native-unpaid','name':'Native preserved obligation','amount':'20.00','late_fee_amount':'3.00','first_due_day':6,'repeat_interval_days':None}]},staff)
    api.publish(version,staff)
    jobs=read()['jobs'];actor=api.actor();run=api.rpc('start_individual_playthrough',{'p_persona_id':persona['persona_id']},actor)
    def snapshot():return api.rpc('get_bill_snapshot',{'p_run_id':run},actor)
    for _ in range(180):
        snap=snapshot();row=snap['run'];stage=row['employment_state']['stage']
        if stage=='complete':break
        action=None
        if stage=='uninitialized':action={'type':'initialize'}
        elif stage=='board':action={'type':'apply','jobId':jobs[0]['job_id']}
        elif stage=='reapply':action={'type':'apply','jobId':jobs[1]['job_id']}
        elif stage=='interview':action={'type':'interview','choice':'current' if row['current_day']==2 else 'purchase'}
        elif stage=='day':
            for bill in snap['bills']:
                if bill['due_day']==row['current_day'] and not bill['paid_at'] and not bill['ignored_at']:
                    api.rpc('ignore_bill',{'p_run_id':run,'p_occurrence_id':bill['playthrough_expense_id']},actor)
            if row['current_scenario_id']:
                choices=api.request('/rest/v1/choices?select=choice_id&scenario_id=eq.'+row['current_scenario_id'],actor=actor)
                request={'p_run_id':run,'p_scenario_id':row['current_scenario_id'],'p_choice_id':choices[0]['choice_id']}
                first=api.rpc('submit_scenario_decision',request,actor)
                assert api.rpc('submit_scenario_decision',request,actor)==first
            action={'type':'continue'}
        else:action={'type':'continue'}
        fresh=snapshot()['run']
        api.rpc('submit_employment_action',{'p_run_id':run,'p_request_id':str(uuid.uuid4()),'p_revision':fresh['employment_state']['revision'],'p_action':action},actor)
    else:raise AssertionError('Individual progression did not terminate')
    final=snapshot();assert final['run']['status']=='completed' and final['run']['current_day']==30
    assert float(final['run']['current_balance'])==11740,final['run']['current_balance']
    assert len([b for b in final['bills'] if b['ignored_at'] and not b['paid_at']])==1
    api.check('individual Day 1–30: real RPC employment, wages, decisions/retries and unpaid obligation',lambda:None)
    host=api.actor();member=api.actor()
    session=api.rpc('configure_host_group_session',{'p_create':True,'p_decision_duration_seconds':120,'p_cac_support_enabled':False},host)
    sid=session['sessionId'];assert session['versionId']==version
    api.rpc('join_group_session',{'p_code':session['joinCode']},member)
    api.rpc('update_group_participant_setup',{'p_session_id':sid,'p_persona_id':persona['persona_id'],'p_ready':True},member)
    state=api.rpc('control_group_session',{'p_session_id':sid,'p_action':'start'},host)
    for _ in range(180):
        assert 'error' not in state,state.get('error')
        if state['status']=='closed':break
        if state.get('activeBill'):
            bill=state['activeBill'];args={'p_session_id':sid,'p_bill_id':bill['billId'],'p_round':bill['round']}
            api.rpc('vote_group_bill',{**args,'p_choice':'ignore'},member)
            api.rpc('control_group_bill',{**args,'p_action':'end_voting'},host)
            state=api.rpc('control_group_bill',{**args,'p_action':'confirm'},host)
            state=api.rpc('control_group_session',{'p_session_id':sid,'p_action':'next'},host)
            continue
        if state['roundState']=='voting':
            if state['roundType']=='job':
                selected=jobs[0 if state['employmentAttempt']==1 else 1]['job_id']
                api.rpc('submit_group_job_vote',{'p_session_id':sid,'p_job_id':selected},member)
            elif state['roundType'] in ('clothing','preparation'):
                option='current' if state['employmentAttempt']==1 else 'purchase'
                api.rpc('submit_group_employment_vote',{'p_session_id':sid,'p_option_id':option},member)
            elif state.get('question'):
                api.rpc('submit_group_vote',{'p_session_id':sid,'p_choice_id':state['question']['choices'][0]['choiceId']},member)
            else:raise AssertionError('Unexpected group voting state: '+str({k:state.get(k) for k in ('roundState','roundType','currentDay','isBillDay')}))
            state=api.rpc('control_group_session',{'p_session_id':sid,'p_action':'end_voting'},host)
        else:state=api.rpc('control_group_session',{'p_session_id':sid,'p_action':'next'},host)
    else:raise AssertionError('Group progression did not terminate')
    assert state['currentDay']==30 and state['roundState']=='completed',state['currentDay']
    # Group paychecks follow existing calendar days 7/14/21/28, rather
    # than the individual's seven-days-after-hiring schedule.
    assert float(state['sharedBalance'])==12340,state['sharedBalance']
    assert float(state['unpaidBillTotal'])==23,state['unpaidBillTotal']
    api.check('group Day 1–30: employment, scheduled paychecks, independent bills and unpaid completion',lambda:None)
    # A subsequent publication cannot rewrite any committed prior run/bill/group.
    with api.cluster.connect() as c:
        old_run=c.execute('SELECT to_jsonb(r) FROM playthroughs r WHERE playthrough_id=%s',(run,)).fetchone()[0]
        old_bills=c.execute('SELECT jsonb_agg(to_jsonb(r)) FROM playthrough_expenses r WHERE playthrough_id=%s',(run,)).fetchone()[0]
        old_group=c.execute('SELECT to_jsonb(r) FROM group_sessions r WHERE session_id=%s',(sid,)).fetchone()[0]
    newer=api.draft(staff);api.publish(newer,staff)
    with api.cluster.connect() as c:
        assert c.execute('SELECT to_jsonb(r) FROM playthroughs r WHERE playthrough_id=%s',(run,)).fetchone()[0]==old_run
        assert c.execute('SELECT jsonb_agg(to_jsonb(r)) FROM playthrough_expenses r WHERE playthrough_id=%s',(run,)).fetchone()[0]==old_bills
        assert c.execute('SELECT to_jsonb(r) FROM group_sessions r WHERE session_id=%s',(sid,)).fetchone()[0]==old_group
    assert snapshot()==final
    refreshed=api.request('/auth/v1/token?grant_type=refresh_token',{'refresh_token':member['refresh_token']});member.update(refreshed)
    assert api.rpc('get_group_session_state',{'p_session_id':sid},member)['versionId']==version
    api.check('post-publication historical run/group/bill pins and actual Auth refresh restoration',lambda:None)


def runtime_diagnostics(api):
    """Report mismatches, never replace approved fingerprints."""
    from pathlib import Path
    import re
    artifact=(Path(__file__).resolve().parents[1]/'docs/sql/install_cms_on_existing_database.sql').read_text()
    section=artifact.split('INSERT INTO cms_private.publication_runtime_contract(signature,definition_hash) VALUES',1)[1].split('-- 5.',1)[0]
    rows=[]
    with api.cluster.connect() as c:
        for signature,expected in re.findall(r"\('([^']+)'\s*,\s*'([a-f0-9]{32})'\)",section):
            actual=c.execute('SELECT md5(pg_get_functiondef(to_regprocedure(%s)))',(signature,)).fetchone()[0]
            if actual!=expected:rows.append({'signature':signature,'expected':expected,'actual':actual})
    print('NATIVE_RUNTIME_DIFFERENCES '+json.dumps(rows),flush=True)


def failure_recovery(api):
    """Inject a real server error after projection, then retry through HTTP."""
    from native_installer_rehearsal import graph
    staff=api.staff_actor;version=api.draft(staff)
    job=api.rpc('cms_read_draft',{'p_version':version},staff)['jobs'][0]
    association,source=association_identity(api,staff,version,job['job_id'])
    definition={'contract':'numerical-provider-v1','kind':'wage','soc':job['soc_code'],'area':job['area_code']}
    api.rpc('cms_confirm_numerical_association',{'p_version':version,'p_revision':0,'p_association':association,'p_table':'jobs','p_row':job['job_id'],'p_column':'median_hourly_wage','p_source':source,'p_definition':definition},staff)
    api.publish(version,staff)
    service={'access_token':api.services.service};state=api.rpc('numerical_refresh_state',{},service)
    payload={'contract':'cms-numerical-v1','request_id':str(uuid.uuid4()),'source_version':version,'association_revision':state['association_revision'],'observations':[{'source_id':source,'observation_id':str(uuid.uuid4()),'value_cents':2345,'provenance':{'period':'2026','association_definition':definition}}]}
    with api.cluster.connect() as c:
        before=graph(c)
        private_before=c.execute("SELECT (SELECT count(*) FROM cms_private.numerical_operations),(SELECT count(*) FROM cms_private.publications)").fetchone()
        c.execute("CREATE FUNCTION public.native_fail_finalize() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.status='published' THEN RAISE EXCEPTION 'native injected finalize failure'; END IF; RETURN NEW; END $$; CREATE TRIGGER native_fail BEFORE UPDATE ON content_versions FOR EACH ROW EXECUTE FUNCTION public.native_fail_finalize()")
    try:
        denied=api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service,True)
        assert 'native injected finalize failure' in denied['message'],denied
        with api.cluster.connect() as c:
            assert graph(c)==before
            assert c.execute("SELECT (SELECT count(*) FROM cms_private.numerical_operations),(SELECT count(*) FROM cms_private.publications)").fetchone()==private_before
            assert c.execute('SELECT count(*) FROM cms_private.maintenance_capabilities').fetchone()[0]==0
            assert c.execute('SELECT count(*) FROM cms_private.publication_permits').fetchone()[0]==0
    finally:
        with api.cluster.connect() as c:c.execute('DROP TRIGGER native_fail ON content_versions; DROP FUNCTION public.native_fail_finalize()')
    committed=api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service)
    assert api.rpc('publish_scenario_source_edition',{'p_catalog':payload},service)==committed
    # Exact concurrent retries must return the same edition and one receipt.
    retry_payload={**payload,'request_id':str(uuid.uuid4()),'source_version':committed}
    state=api.rpc('numerical_refresh_state',{},service)
    retry_payload['source_version']=state['source_version'];retry_payload['association_revision']=state['association_revision']
    retry_payload['observations']=[{**payload['observations'][0],'observation_id':str(uuid.uuid4()),'value_cents':2400}]
    replies=concurrent_requests(api,None,[lambda:api.rpc('publish_scenario_source_edition',{'p_catalog':retry_payload},service),lambda:api.rpc('publish_scenario_source_edition',{'p_catalog':retry_payload},service)],True)
    assert replies[0]==replies[1]
    api.check('native finalization failure: full graph/receipt rollback, recovery and concurrent identical retry',lambda:None)


def legacy_jobs(api):
    import test_cms_jobs_local_api
    __import__('importlib').reload(test_cms_jobs_local_api).main()
    api.check('converted immutable job API fixtures',lambda:None)


def legacy_personas(api):
    import test_cms_personas_local_api
    __import__('importlib').reload(test_cms_personas_local_api).main()
    api.check('converted immutable persona API fixtures',lambda:None)


def worker(api):
    import subprocess
    from native_release_baseline import ROOT
    staff=api.staff_actor;version=api.draft(staff)
    job=api.rpc('cms_read_draft',{'p_version':version},staff)['jobs'][0]
    association,source=association_identity(api,staff,version,job['job_id'])
    definition={'contract':'numerical-provider-v1','kind':'wage','soc':job['soc_code'],'area':job['area_code']}
    api.rpc('cms_confirm_numerical_association',{'p_version':version,'p_revision':0,'p_association':association,'p_table':'jobs','p_row':job['job_id'],'p_column':'median_hourly_wage','p_source':source,'p_definition':definition},staff)
    api.publish(version,staff)
    from native_installer_rehearsal import graph
    with api.cluster.connect() as c:before=graph(c)
    completed=subprocess.run(['node',str(ROOT/'tools/native_refresh_worker.mjs')],env={**api.cluster.environment,'CAC_NATIVE_CONTEXT':str(api.cluster.context)},capture_output=True,text=True,timeout=120)
    assert completed.returncode==0,completed.stdout+completed.stderr
    print(completed.stdout.strip(),flush=True)
    # Native SQL preservation checks validate the mapped new graph internally;
    # additionally prove every preexisting row survived byte-for-byte.
    with api.cluster.connect() as c:
        after=graph(c)
        for table,rows in before.items():
            if table=='public.game_data_refresh_runs':continue  # Operational claim/receipt state.
            unchanged={json.dumps(row,sort_keys=True,default=str) for row in after[table]}
            assert all(json.dumps(row,sort_keys=True,default=str) in unchanged for row in rows),table
    api.check('real worker-to-API maintenance publication and preexisting relational preservation',lambda:None)


def publication_contract(api):
    """Preflight rejects broken selectable copy, but accepts empty optional pools."""
    from native_release_baseline import ROOT
    staff=api.staff_actor;version=api.draft(staff)
    with api.cluster.connect() as c:
        original=c.execute("SELECT c.choice_id,c.response_text FROM choices c JOIN scenarios s USING(scenario_id,version_id) JOIN scenario_library_metadata m USING(scenario_id,version_id) WHERE c.version_id=%s AND m.engine='ordinary' AND m.enabled AND s.persona_intent IS NOT NULL LIMIT 1",(version,)).fetchone()
    if original:
        with api.cluster.connect() as c:
            c.execute("SELECT set_config('request.jwt.claims',%s,false)",(json.dumps({'sub':staff['id'],'role':'authenticated'}),))
            c.execute("UPDATE choices SET response_text='' WHERE choice_id=%s",(original[0],))
        report=api.rpc('cms_publication_preflight',{'p_version':version},staff)
        assert not report['can_publish'] and any(f['code']=='SCN-PLAYABLE-CONTENT' and f['severity']=='blocker' for f in report['findings'])
        denied=api.rpc('cms_publish_draft',{'p_version':version,'p_revision':report['revision'],'p_request':str(uuid.uuid4()),'p_validator':report['validator'],'p_heads':report['heads']},staff,True)
        assert 'code' in denied
        with api.cluster.connect() as c:
            c.execute("SELECT set_config('request.jwt.claims',%s,false)",(json.dumps({'sub':staff['id'],'role':'authenticated'}),))
            c.execute('UPDATE choices SET response_text=%s WHERE choice_id=%s',(original[1],original[0]))
    else:raise AssertionError('Preflight test needs an ordinary scenario fixture')
    with api.cluster.connect() as c:
        c.execute((ROOT/'supabase/tests/fixtures/cms-publication-source.sql').read_text())
        minimal=str(c.execute('SELECT pg_temp.publication_source(true,10000)').fetchone()[0])
    bundle=api.rpc('cms_read_draft',{'p_version':minimal},staff)
    assert len(bundle['personas'])>=2 and len(bundle['jobs'])>=2 and not bundle['scenarios']
    actor=api.actor();run=api.rpc('start_individual_playthrough',{'p_persona_id':bundle['personas'][0]['persona_id']},actor)
    placeholders=[]
    for _ in range(160):
        row=api.rpc('get_bill_snapshot',{'p_run_id':run},actor)['run'];stage=row['employment_state']['stage']
        if stage=='complete':break
        if stage=='uninitialized':action={'type':'initialize'}
        elif stage in ('board','reapply'):action={'type':'apply','jobId':bundle['jobs'][stage=='reapply']['job_id']}
        elif stage=='interview':action={'type':'interview','choice':'current' if row['current_day']==2 else 'purchase'}
        else:
            assert row['current_scenario_id'] is None
            if stage=='day':placeholders.append(row['current_day'])
            action={'type':'continue'}
        api.rpc('submit_employment_action',{'p_run_id':run,'p_request_id':str(uuid.uuid4()),'p_revision':row['employment_state']['revision'],'p_action':action},actor)
    else:raise AssertionError('Placeholder-only run did not complete')
    assert row['status']=='completed' and row['current_day']==30 and 1 in placeholders
    api.check('preflight rejects broken selectable copy; two-persona minimal publication completes Day 30 via placeholders',lambda:None)


def authorization(api):
    staff=api.staff_actor;other=api.actor();anonymous=api.actor()
    bundle=api.rpc('cms_read_draft',{'p_version':api.default_version},staff)
    persona=bundle['personas'][0]['persona_id']
    run=api.rpc('start_individual_playthrough',{'p_persona_id':persona},staff)
    before=api.rpc('get_bill_snapshot',{'p_run_id':run},staff)
    assert before['run']['owner_user_id']==staff['id']
    for actor in (other,anonymous):
        assert api.request('/rest/v1/playthroughs?playthrough_id=eq.'+run,actor=actor)==[]
        assert api.rpc('get_bill_snapshot',{'p_run_id':run},actor) is None
        denied=api.rpc('submit_employment_action',{'p_run_id':run,'p_request_id':str(uuid.uuid4()),'p_revision':0,'p_action':{'type':'initialize'}},actor,True)
        assert denied['code']=='P0001' and denied['message']=='Run unavailable',denied
    api.request('/rest/v1/playthroughs?playthrough_id=eq.'+run,{'current_balance':1},staff,method='PATCH',allow=(401,403))
    assert api.rpc('get_bill_snapshot',{'p_run_id':run},staff)==before
    for actor in (staff,other,anonymous):
        denied=api.rpc('numerical_refresh_state',{},actor,True)
        assert denied['code']=='42501',denied
    denied=api.rpc('configure_host_group_session',{'p_create':True,'p_decision_duration_seconds':120,'p_cac_support_enabled':False},staff,True)
    assert denied['code']=='42501',denied
    with api.cluster.connect() as c:c.execute('UPDATE cac_staff SET active=false WHERE user_id=%s',(staff['id'],))
    try:
        assert api.rpc('is_cac_staff',{},staff) is False
        assert api.rpc('is_individual_player',{},staff) is False
        assert api.rpc('get_bill_snapshot',{'p_run_id':run},staff) is None
        refreshed=api.request('/auth/v1/token?grant_type=refresh_token',{'refresh_token':staff['refresh_token']});staff.update(refreshed)
        assert api.rpc('is_individual_player',{},staff) is False
    finally:
        with api.cluster.connect() as c:c.execute('UPDATE cac_staff SET active=true WHERE user_id=%s',(staff['id'],))
    assert api.rpc('get_bill_snapshot',{'p_run_id':run},staff)==before
    api.check('real JWT cross-owner denial, protected balance, maintenance isolation, staff group exclusion and revocation before/after token refresh',lambda:None)


def staff_publication_contract(api):
    staff=api.staff_actor;second=api.staff();outsider=api.actor(True)
    old=api.draft(staff);new=api.draft(staff)
    before=api.rpc('cms_read_draft',{'p_version':new},staff)
    report=api.rpc('cms_publication_preflight',{'p_version':new},staff)
    assert report==api.rpc('cms_publication_preflight',{'p_version':new},staff)
    assert before==api.rpc('cms_read_draft',{'p_version':new},staff)
    args={'p_version':new,'p_revision':report['revision'],'p_request':str(uuid.uuid4()),'p_validator':report['validator'],'p_heads':report['heads']}
    for actor in (outsider,api.anonymous):assert api.rpc('cms_publish_draft',args,actor,True)['code']=='42501'
    assert api.rpc('cms_publish_draft',{**args,'p_revision':args['p_revision']+1},staff,True)['code']=='40001'
    for wrong in ({'p_validator':'unreviewed'},{'p_heads':{}}):
        assert 'code' in api.rpc('cms_publish_draft',{**args,**wrong},staff,True)
    committed=api.rpc('cms_publish_draft',args,staff)
    assert api.rpc('cms_publish_draft',args,staff)==committed
    assert 'code' in api.rpc('cms_publish_draft',args,second,True)
    assert new in [p['version_id'] for p in api.rpc('cms_list_publications',{},staff)]
    assert new not in [p['version_id'] for p in api.rpc('cms_list_drafts',{},staff)]
    old_report=api.rpc('cms_publication_preflight',{'p_version':old},staff)
    assert any(f['code']=='PUB-ORDER' for f in old_report['findings'])
    recovery={'p_version':old,'p_revision':0,'p_source':new,'p_name':'Native recovered overtaken draft','p_request':str(uuid.uuid4())}
    recovered=api.rpc('cms_recover_draft',recovery,staff)
    assert api.rpc('cms_recover_draft',recovery,staff)==recovered
    assert api.rpc('cms_read_draft',{'p_version':recovered},staff)['workspace']['source_version']==new
    api.check('staff publication preflight/read-only review, protected contracts, exact actor-bound receipt and overtaken draft recovery',lambda:None)
