-- Run only in the named team6310-phase2-verification Docker database.
-- The source row is genuine. The replay receipt and effect are simulated.
BEGIN;

DO $fixture$
DECLARE
 source constant uuid := '31d5be4f-5674-4b19-985c-63a1b94be828';
 existing_review constant uuid := '3990534b-08c6-4b18-81f4-326282947d22';
 label constant text := '[LOCAL TEST] Archived BLS Wage Replay';
 archive_url constant text := 'https://www.bls.gov/oes/2023/may/oes_12060.htm';
 series constant text := 'OEUM001206000000041201108';
 hourly constant numeric := 12.96;
 initial_wage constant numeric := 12.00;
 v uuid; job uuid; staff uuid; rev integer;
 op uuid := gen_random_uuid();
 observation uuid := gen_random_uuid();
 connection cms_private.numerical_associations;
 provenance jsonb; entry jsonb; display jsonb;
 preserved_source text; preserved_fixture text; preserved_runs text;
BEGIN
 IF to_regclass('cron.job') IS NOT NULL
   OR cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',source,'group',source)
   OR NOT EXISTS (SELECT 1 FROM cms_private.workspaces WHERE version_id=existing_review
     AND name='[LOCAL TEST] Automatic Updates Manual Review' AND source_version=source)
 THEN RAISE EXCEPTION 'Expected the existing isolated verification database'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.workspaces WHERE name=label) THEN
   RAISE EXCEPTION 'The separate archived wage replay draft already exists';
 END IF;

 SELECT u.id INTO STRICT staff FROM auth.users u JOIN public.cac_staff s ON s.user_id=u.id
 WHERE u.email='cac-admin@local.test' AND s.active;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('role','authenticated','sub',staff,'is_anonymous',false)::text,true);
 preserved_source:=md5(cms_private.content_snapshot(source)::text);
 preserved_fixture:=md5(cms_private.content_snapshot(existing_review)::text);
 SELECT md5(jsonb_agg(to_jsonb(p) ORDER BY playthrough_id)::text) INTO preserved_runs FROM public.playthroughs p;

 v:=public.cms_create_draft(source,label,gen_random_uuid());
 display:=public.cms_save_job(v,0,gen_random_uuid(),NULL,jsonb_build_object(
   'title','Cashiers — May 2023 BLS archive (local replay)',
   'description','Manual verification only. Official archived wage input with a simulated application in this unpublished draft.',
   'soc_code','41-2011','area_code','12060','area_name','Atlanta-Sandy Springs-Roswell, GA',
   'geography_level','MSA','hours_per_week',40,'wage_year',2023,
   'median_hourly_wage',initial_wage,'wage_source_url',archive_url,'is_active',false,'is_approved',false));
 job:=(display->>'job_id')::uuid;
 rev:=(display->>'revision')::integer;
 -- Exercise the draft save path. The maintenance publisher would advance the head,
 -- so the effect is recorded below as a fixture instead of calling the publisher.
 display:=public.cms_save_job(v,rev,gen_random_uuid(),job,jsonb_build_object('median_hourly_wage',hourly));
 rev:=(display->>'revision')::integer;
 PERFORM public.cms_set_numerical_connection(v,rev,'jobs',job,'median_hourly_wage','confirm','wage');
 SELECT * INTO STRICT connection FROM cms_private.numerical_associations a
 WHERE a.version_id=v AND a.table_name='jobs' AND a.row_id=job AND a.column_name='median_hourly_wage';
 provenance:=jsonb_build_object('fixture','archived BLS source, simulated local application',
   'provider','bls-oews','period',2023,'soc','41-2011','area','12060',
   'association_definition',connection.definition,
   'source_observation',jsonb_build_object('series',series,'unit','hourly','amount',hourly,
     'period','A01','archive_period','May 2023','archive_url',archive_url));
 entry:=jsonb_build_object('observation_id',observation,'source_id',connection.source_id,'value_cents',(hourly*100)::integer,'provenance',provenance);
 INSERT INTO cms_private.numerical_observations(observation_id,source_id,value_cents,provenance)
 VALUES(observation,connection.source_id,(hourly*100)::integer,provenance);
 INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result)
 VALUES(op,v,v,jsonb_build_object('fixture','archived BLS source, simulated local application',
   'request_id',op,'source_version',v,'observations',jsonb_build_array(entry)),
   '{"status":"fixture","fixture":"simulated local application only"}');
 INSERT INTO cms_private.numerical_effects(version_id,association_id,observation_id,before_cents,after_cents)
 VALUES(v,connection.association_id,observation,(initial_wage*100)::integer,(hourly*100)::integer);

 display:=public.cms_numerical_field_details(v,'jobs',job,'median_hourly_wage');
 IF (display->>'value')::numeric IS DISTINCT FROM hourly
   OR (display#>>'{wage_context,weekly_gross}')::numeric IS DISTINCT FROM hourly*40
   OR display#>>'{source_evidence,archive_url}' IS DISTINCT FROM archive_url
   OR display#>>'{source_evidence,series}' IS DISTINCT FROM series
   OR (display#>>'{source_evidence,input}')::numeric IS DISTINCT FROM hourly
   OR display#>>'{source_evidence,simulated}' IS DISTINCT FROM 'true'
   OR display#>>'{history,0,simulated}' IS DISTINCT FROM 'true'
   OR (display#>>'{history,0,before_cents}')::integer IS DISTINCT FROM (initial_wage*100)::integer
 THEN RAISE EXCEPTION 'Unexpected archived evidence, draft wage, or history'; END IF;

 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',source,'group',source)
   OR preserved_source IS DISTINCT FROM md5(cms_private.content_snapshot(source)::text)
   OR preserved_fixture IS DISTINCT FROM md5(cms_private.content_snapshot(existing_review)::text)
   OR preserved_runs IS DISTINCT FROM (SELECT md5(jsonb_agg(to_jsonb(p) ORDER BY playthrough_id)::text) FROM public.playthroughs p)
 THEN RAISE EXCEPTION 'The published source, existing fixture, or playthroughs changed'; END IF;
 RAISE NOTICE 'Archived BLS replay draft %, job %, saved wage %, hourly input %',v,job,display->>'value',display#>>'{source_evidence,input}';
END $fixture$;
COMMIT;
