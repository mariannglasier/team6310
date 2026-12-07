-- Verification against an isolated local stack with a publishable edition and CAC fixtures.
\set ON_ERROR_STOP on
BEGIN;

SELECT set_config('request.jwt.claim.sub',
 (SELECT user_id::text FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),true);
SELECT set_config('request.jwt.claim.role','authenticated',true);

-- The runtime contract is migration metadata, not a publication prerequisite.
UPDATE cms_private.publication_runtime_contract SET definition_hash=md5('fixture mismatch')
WHERE signature='public.submit_employment_action(uuid,uuid,integer,jsonb)';

DO $$
DECLARE
 initial_live uuid := public.get_live_content_version();
 older uuid;
 newer uuid;
 refresh uuid := gen_random_uuid();
 operation uuid := gen_random_uuid();
 player uuid := gen_random_uuid();
 persona uuid;
 run uuid;
 hosted_group jsonb;
 fact record;
 report jsonb;
 refresh_state jsonb;
BEGIN
 ASSERT initial_live IS NOT NULL;
 SELECT * INTO STRICT fact FROM public.cac_service_facts ORDER BY fact_id LIMIT 1;
 older := public.cms_create_draft(initial_live,'Older edition for Live test',gen_random_uuid());
 newer := public.cms_create_draft(initial_live,'Newer edition for Live test',gen_random_uuid());

 BEGIN
   PERFORM public.cms_set_live_content_version(older);
   RAISE EXCEPTION 'Activation accepted a draft';
 EXCEPTION WHEN invalid_parameter_value THEN NULL;
 END;

 PERFORM public.cms_set_cac_facts(older,0,gen_random_uuid(),fact.reporting_year,jsonb_build_array(
   jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value',(fact.value+1)::text)));
 PERFORM public.cms_set_cac_facts(newer,0,gen_random_uuid(),fact.reporting_year,jsonb_build_array(
   jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value',(fact.value+2)::text)));

 report := public.cms_publication_preflight(newer);
 ASSERT (report->>'can_publish')::boolean;
 ASSERT NOT EXISTS (SELECT FROM jsonb_array_elements(report->'findings') f WHERE f->>'code'='PUB-MANDATORY-UNPROVEN');
 PERFORM public.cms_publish_draft(newer,1,gen_random_uuid(),report->>'validator',report->'heads');
 ASSERT public.get_live_content_version() = initial_live;
 ASSERT (SELECT value=fact.value+2 FROM public.cac_service_facts WHERE fact_id=fact.fact_id);

 report := public.cms_publication_preflight(older);
 ASSERT (report->>'can_publish')::boolean;
 ASSERT EXISTS(SELECT FROM jsonb_array_elements(report->'findings') f WHERE f->>'code'='PUB-ORDER' AND f->>'severity'='warning');
 PERFORM public.cms_publish_draft(older,1,gen_random_uuid(),report->>'validator',report->'heads');
 ASSERT public.get_live_content_version() = initial_live;

 PERFORM public.cms_set_live_content_version(older);
 ASSERT public.get_live_content_version() = older;
 ASSERT (SELECT value=fact.value+2 FROM public.cac_service_facts WHERE fact_id=fact.fact_id);
 ASSERT (SELECT value=fact.value+1 FROM cms_private.cac_facts(older)
   WHERE service_key=fact.service_key AND fact_key=fact.fact_key AND reporting_year=fact.reporting_year);
 ASSERT cms_private.publication_heads()->>'newest'=newer::text;
 ASSERT cms_private.publication_heads()->>'group'=older::text;
 ASSERT public.cms_read_draft(older)->'edition'->>'status'='published';
 ASSERT EXISTS (SELECT FROM jsonb_array_elements(public.cms_list_publications()) p
   WHERE p->>'version_id'=older::text AND (p->>'is_live')::boolean);

 INSERT INTO auth.users(id,is_anonymous) VALUES(player,true);
 PERFORM set_config('request.jwt.claim.sub',player::text,true);
 PERFORM set_config('request.jwt.claims',
   jsonb_build_object('sub',player,'role','authenticated','is_anonymous',true)::text,true);
 SELECT persona_id INTO STRICT persona FROM public.personas WHERE version_id=older LIMIT 1;
 run := public.start_individual_playthrough(persona);
 hosted_group := public.configure_host_group_session(true,90);
 ASSERT (SELECT version_id=older FROM public.playthroughs WHERE playthrough_id=run);
 ASSERT (hosted_group->>'versionId')::uuid=older;

 BEGIN
   PERFORM public.cms_set_live_content_version(newer);
   RAISE EXCEPTION 'Non-staff changed Live';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
 ASSERT public.get_live_content_version() = older;

 -- The scheduled worker uses the Live edition, even behind the newest edition.
 PERFORM set_config('request.jwt.claim.sub','',true);
 PERFORM set_config('request.jwt.claim.role','service_role',true);
 PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
 refresh_state := public.numerical_refresh_state();
 ASSERT refresh_state->>'source_version'=older::text;
 BEGIN
   PERFORM public.publish_scenario_source_edition(jsonb_build_object(
     'contract',refresh_state->'contract','request_id',gen_random_uuid(),
     'source_version',newer,'configuration_fingerprint',refresh_state->'configuration_fingerprint',
     'observations','[]'::jsonb));
   RAISE EXCEPTION 'Worker accepted a non-live source edition';
 EXCEPTION WHEN serialization_failure THEN NULL;
 END;

 -- Exercise the same capability and publication path as a validated refresh.
 INSERT INTO cms_private.maintenance_capabilities
 VALUES(refresh,older,operation,pg_current_xact_id());
 ASSERT cms_private.create_content_draft(older,'Maintenance edition for Live test',operation)=refresh;
 report := cms_private.content_preflight(refresh);
 PERFORM cms_private.publish_content_draft(refresh,0,operation,report->>'validator',report->'heads');
 ASSERT public.get_live_content_version() = refresh;
 ASSERT (SELECT value=fact.value+2 FROM public.cac_service_facts WHERE fact_id=fact.fact_id);
 ASSERT (SELECT value=fact.value+1 FROM cms_private.cac_facts(refresh)
   WHERE service_key=fact.service_key AND fact_key=fact.fact_key AND reporting_year=fact.reporting_year);
 ASSERT (SELECT version_id=older FROM public.playthroughs WHERE playthrough_id=run);
 ASSERT (SELECT version_id=older FROM public.group_sessions WHERE session_id=(hosted_group->>'sessionId')::uuid);
END $$;
ROLLBACK;
