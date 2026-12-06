"""Stage rehearsal entry point used by the owned native installer harness."""
from time import monotonic

import psycopg

from build_cms_numerical_installation import OUTPUT, STAGES


def expect_failure(connection, script, message):
    try:
        connection.execute(script)
    except psycopg.Error as error:
        connection.execute('ROLLBACK')
        if message not in (error.diag.message_primary or ''):
            raise
    else:
        raise AssertionError(f'Expected failure: {message}')


def rehearse_stages(connection):
    """Exercise actual checked-in SQL after the foundation fixture rehearsal."""
    if not connection.execute("SELECT current_setting('cac.fixture_id',true)").fetchone()[0]:
        raise RuntimeError('Owned fixture marker required')
    scripts = [(OUTPUT / f'{name}.sql').read_text() for name, _ in STAGES]
    results = []
    expect_failure(connection, scripts[1], 'CMS-STAGE-CONSTRAINT')
    expect_failure(connection, scripts[2], 'CMS-STAGE-CONSTRAINT')
    progress = (OUTPUT / 'verify_installation_progress.sql').read_text()
    verify_progress(connection, progress, 1)
    for number, script in enumerate(scripts, 2):
        injected = script.replace(
            "NOTIFY pgrst,'reload schema';",
            "DO $$ BEGIN RAISE EXCEPTION 'injected stage failure'; END $$;",
            1,
        )
        expect_failure(connection, injected, 'injected stage failure')
        started = monotonic()
        result = connection.execute(script)
        while result.nextset():
            pass
        assert result.fetchone() == (f'{number:02d}', 'committed and verified')
        results.append({
            'test': f'stage {number:02d} committed, preserved data and rejected injected pre-commit failure',
            'passed': True,
            'seconds': round(monotonic() - started, 3),
        })
        duplicate_error = 'CMS-STAGE-CONSTRAINT' if number == 2 else 'CMS-STAGE-ORDER'
        expect_failure(connection, script, duplicate_error)
        verify_progress(connection, progress, number)
    results.append({'test': 'final read-only verification and duplicate/out-of-order guards', 'passed': True})
    return results


def verify_progress(connection, script, stage):
    result = connection.execute(script)
    while result.description is None or result.description[0].name != 'last_verified_stage':
        if not result.nextset():
            raise AssertionError('Progress query returned no stage')
    assert result.fetchone() == (stage, 'committed and verified')


def verify_staff_workflow(connection):
    """Use SQL roles and fixture claims to test installed APIs in a rollback."""
    import json
    from uuid import uuid4

    from psycopg.types.json import Jsonb

    if not connection.execute("SELECT current_setting('cac.fixture_id',true)").fetchone()[0]:
        raise RuntimeError('Owned fixture marker required')
    baseline = connection.execute('SELECT cms_private.publication_heads()').fetchone()[0]
    source = baseline['individual']
    assert source == baseline['group']
    staff, ordinary = uuid4(), uuid4()

    def execute(query, *parameters):
        return connection.execute(query, parameters or None).fetchone()[0]

    def actor(role, user=None):
        connection.execute('RESET ROLE')
        connection.execute(f'SET LOCAL ROLE {role}')
        claims = {'role': role, 'is_anonymous': False}
        if user:
            claims['sub'] = str(user)
        execute("SELECT set_config('request.jwt.claims',%s,true)", json.dumps(claims))

    def deny(query, *parameters):
        try:
            with connection.transaction():
                execute(query, *parameters)
        except psycopg.errors.InsufficientPrivilege:
            return
        raise AssertionError(f'Unexpected permission: {query}')

    with connection.transaction(force_rollback=True):
        connection.execute('INSERT INTO auth.users(id,email) VALUES (%s,%s),(%s,%s)',
                           (staff, f'{staff}@example.invalid', ordinary, f'{ordinary}@example.invalid'))
        connection.execute('INSERT INTO public.cac_staff(user_id,active) VALUES (%s,true)', (staff,))
        for role, user in [('anon', None), ('authenticated', ordinary), ('service_role', None)]:
            actor(role, user)
            deny('SELECT public.cms_numerical_overview(%s)', source)
            deny('SELECT count(*) FROM cms_private.provider_observations')
            if role != 'service_role':
                deny('SELECT public.numerical_refresh_state()')

        actor('authenticated', staff)
        draft = execute("SELECT public.cms_create_draft(%s,'Stage rehearsal',%s)", source, uuid4())
        content = execute('SELECT public.cms_read_draft(%s)', draft)
        job = content['jobs'][0]['job_id']
        scenario = content['scenarios'][0]['scenario_id']
        wage_sql = "SELECT public.cms_numerical_field_details(%s,'jobs',%s,'median_hourly_wage')"
        change_sql = """SELECT public.cms_set_numerical_connection(
            %s,%s,'jobs',%s,'median_hourly_wage',%s,%s)"""
        assert execute('SELECT public.cms_numerical_overview(%s)', draft)
        assert execute("SELECT public.cms_fact_observation_preview(%s,%s,'general')", draft, scenario)
        assert execute(wage_sql, draft, job)['calculations'][0]['key'] == 'wage'
        assert execute(change_sql, draft, 0, job, 'confirm', 'wage') == 1
        assert execute(change_sql, draft, 1, job, 'pause', None) == 2
        assert execute(wage_sql, draft, job)['status'] == 'paused'
        assert execute(change_sql, draft, 2, job, 'confirm', 'wage') == 3
        assert execute("""SELECT public.cms_save_job(
            %s,3,%s,%s,'{"median_hourly_wage":23.45}'::jsonb)""", draft, uuid4(), job)['revision'] == 4
        assert execute(wage_sql, draft, job)['overridden']
        assert execute(change_sql, draft, 4, job, 'confirm', 'wage') == 5
        assert not execute(wage_sql, draft, job)['overridden']
        report = execute('SELECT public.cms_publication_preflight(%s)', draft)
        assert report['can_publish'], report
        receipt = execute('SELECT public.cms_publish_draft(%s,5,%s,%s,%s)',
                          draft, uuid4(), report['validator'], Jsonb(report['heads']))
        assert receipt['version_id'] == str(draft)

        actor('service_role')
        state = execute('SELECT public.numerical_refresh_state()')
        assert state['source_version'] == str(draft)
        item = next(a for a in state['associations'] if a['column_name'] == 'median_hourly_wage')
        operation = str(uuid4())
        payload = {
            'contract': 'cms-numerical-v1', 'request_id': operation,
            'source_version': str(draft), 'association_revision': state['association_revision'],
            'observations': [{
                'observation_id': str(uuid4()), 'source_id': item['source_id'],
                'value_cents': 2500,
                'provenance': {'period': '2026', 'association_definition': item['definition']},
            }],
        }
        execute("SELECT public.record_provider_observation(%s,'simulation-numerical-v1','{}'::jsonb)",
                operation)
        changed = execute('SELECT public.publish_scenario_source_edition(%s)', Jsonb(payload))
        assert changed != draft
        assert execute('SELECT public.publish_scenario_source_edition(%s)', Jsonb(payload)) == changed
        actor('authenticated', staff)
        associations = execute('SELECT public.cms_numerical_associations(%s)', changed)
        updated_job = associations['associations'][0]['row_id']
        details = execute(wage_sql, changed, updated_job)
        assert details['observation']['period'] == '2026'
        assert details['history'][0]['after_cents'] == 2500
        assert execute(wage_sql, draft, job)['value'] == 23.45
    assert execute('SELECT cms_private.publication_heads()') == baseline


def verify_destination_eligibility(c):
    """Test confirmation and staff/maintenance publication on the owned fixture."""
    import json
    from pathlib import Path
    from uuid import uuid4

    from psycopg.types.json import Jsonb

    if not c.execute("SELECT current_setting('cac.fixture_id',true)").fetchone()[0]:
        raise RuntimeError('Owned fixture marker required')
    with c.transaction(force_rollback=True):
        migration = (Path(__file__).resolve().parents[1] / 'supabase/migrations' /
                     '20261202000000_numerical_destination_eligibility.sql')
        body = migration.read_text().strip()
        assert body.startswith('BEGIN;') and body.endswith('COMMIT;')
        c.execute(body.removeprefix('BEGIN;').removesuffix('COMMIT;'))
        staff = uuid4()
        c.execute("INSERT INTO auth.users(id,email) VALUES (%s,'eligibility@example.invalid')",(staff,))
        c.execute("INSERT INTO public.cac_staff(user_id,active) VALUES (%s,true)",(staff,))
        def actor(role):
            c.execute('RESET ROLE')
            c.execute(f'SET LOCAL ROLE {role}')
            claims = {'role': role, 'is_anonymous': False}
            if role == 'authenticated':
                claims['sub'] = str(staff)
            c.execute("SELECT set_config('request.jwt.claims',%s,true)", (json.dumps(claims),))

        def q(sql, *args):
            return c.execute(sql, args).fetchone()[0]

        source=q("SELECT cms_private.publication_heads()->>'individual'")
        actor('authenticated')
        draft=q("SELECT public.cms_create_draft(%s,'Eligibility rehearsal',%s)",source,uuid4())
        content=q('SELECT public.cms_read_draft(%s)',draft)
        tax=next(s for s in content['scenarios'] if s['title']=='Configured tax')
        tax_choice=next(x for x in content['choices'] if x['scenario_id']==tax['scenario_id'])
        ordinary=[x for x in content['choices'] if x['scenario_id']!=tax['scenario_id']][:2]
        assert len(ordinary)==2
        c.execute('RESET ROLE')
        for i, choice in enumerate(ordinary):
            c.execute('UPDATE public.choices SET choice_text=%s,response_text=%s WHERE choice_id=%s', (['Spend $31.00','Pay $49 today'][i],['Your charge was $31.00.','You saved $ 49.00.'][i],choice['choice_id']))
        c.execute("UPDATE public.scenarios SET title='Time to file taxes' WHERE scenario_id=%s",(ordinary[0]['scenario_id'],))
        actor('authenticated')
        field="SELECT public.cms_numerical_field_details(%s,'choices',%s,%s)"
        change='SELECT public.cms_set_numerical_connection(%s,%s,%s,%s,%s,%s,%s)'
        assert not q(field,draft,tax_choice['choice_id'],'balance_change')['calculations']
        for i, choice in enumerate(ordinary):
            column=['balance_change','upfront_cost'][i]
            details=q(field,draft,choice['choice_id'],column)
            assert details['calculations'] and not details['unavailable_reason']
            assert q(change,draft,i,'choices',choice['choice_id'],column,'confirm',details['calculations'][0]['key'])==i+1
        expense=content['expenses'][0]['expense_id']
        rent="SELECT public.cms_numerical_field_details(%s,'persona_expenses',%s,'amount')"
        options=q(rent,draft,expense)['calculations']
        rent_key=next(x['key'] for x in options if x['provider']=='RentCast')
        cpi_key=next(x['key'] for x in options if x['provider']=='BLS Consumer Price Index')
        assert q(change,draft,2,'persona_expenses',expense,'amount','confirm',rent_key)==3
        assert q(change,draft,3,'persona_expenses',expense,'amount','confirm',cpi_key)==4
        entries=q('SELECT public.cms_numerical_associations(%s)',draft)['associations']
        expense_assoc=[x for x in entries if x['row_id']==expense and x['column_name']=='amount']
        assert len(expense_assoc)==1 and expense_assoc[0]['definition']['key']==cpi_key
        active=expense_assoc[0]
        try:
            with c.transaction():
                q("SELECT public.cms_confirm_numerical_association(%s,4,%s,'persona_expenses',%s,'amount',%s,%s,false)",draft,uuid4(),expense,uuid4(),Jsonb(active['definition']))
        except psycopg.Error as error:
            assert error.sqlstate=='23505',error
        else: raise AssertionError('duplicate association accepted')
        report=q('SELECT public.cms_publication_preflight(%s)',draft)
        assert report['can_publish'],report
        q('SELECT public.cms_publish_draft(%s,4,%s,%s,%s)',draft,uuid4(),report['validator'],Jsonb(report['heads']))
        actor('service_role')
        state=q('SELECT public.numerical_refresh_state()')
        choices=[x for x in state['associations'] if x['table_name']=='choices']
        assert len(choices)==2 and all(not x['requires_tax_copy_approval'] for x in choices)
        entry=next(x for x in choices if x['column_name']=='balance_change')
        payload = {
            'contract': 'cms-numerical-v1',
            'request_id': str(uuid4()),
            'source_version': state['source_version'],
            'association_revision': state['association_revision'],
            'observations': [{
                'observation_id': str(uuid4()),
                'source_id': entry['source_id'],
                'value_cents': entry['effective_cents'] - 100,
                'provenance': {'association_definition': entry['definition']},
            }],
        }
        q("SELECT public.record_provider_observation(%s,'simulation-numerical-v1','{}'::jsonb)",payload['request_id'])
        new = q('SELECT public.publish_scenario_source_edition(%s)',Jsonb(payload))
        assert str(new)!=str(draft)
        actor('authenticated')
        after=q('SELECT public.cms_numerical_associations(%s)',new)['associations']
        match=next(x for x in after if x['association_id']==entry['association_id'])
        assert q(field,new,match['row_id'],entry['column_name'])['value']==(entry['effective_cents']-100)/100
        old = next(x for x in ordinary if x['choice_id'] == entry['row_id'])
        assert q(field,draft,old['choice_id'],entry['column_name'])['value'] == entry['effective_cents']/100
