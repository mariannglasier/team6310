-- Run ONLY on a separate disposable clone with the forward correction installed.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE run public.playthroughs; result jsonb; req uuid:=gen_random_uuid();
 staff uuid; draft uuid; report jsonb; p uuid; sid uuid; prior jsonb; bills bigint; i integer; bid uuid; action jsonb; run_id uuid;
BEGIN
 SELECT * INTO STRICT run FROM public.playthroughs
 WHERE version_id=(SELECT version_id FROM public.content_versions WHERE version_number=9007)
 AND employment_state->>'stage'='application-result' LIMIT 1;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',run.owner_user_id,'role','authenticated','is_anonymous',true)::text,true);
 PERFORM set_config('request.jwt.claim.sub',run.owner_user_id::text,true);
 SELECT count(*) INTO bills FROM public.playthrough_expenses WHERE playthrough_id=run.playthrough_id;
 BEGIN
  EXECUTE $old$CREATE OR REPLACE FUNCTION public.manage_scheduled_scenario_progression() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE candidates integer; selected_id uuid; library_edition boolean;
BEGIN
 IF OLD.current_scenario_id IS NOT NULL
 AND (NEW.current_day IS DISTINCT FROM OLD.current_day OR NEW.employment_state->>'stage'='complete')
 AND NOT EXISTS(SELECT 1 FROM public.player_responses pr JOIN public.choices c ON c.choice_id=pr.choice_id
 WHERE pr.playthrough_id=OLD.playthrough_id AND c.scenario_id=OLD.current_scenario_id AND pr.version_id=OLD.version_id)
 THEN RAISE EXCEPTION 'Complete the current scenario before continuing'; END IF;
 IF NEW.current_day IS DISTINCT FROM OLD.current_day THEN NEW.current_scenario_id:=NULL; END IF;
 IF NEW.current_scenario_id IS NULL AND NEW.employment_state->>'stage'='day' AND NEW.status='active'
 AND NEW.current_day BETWEEN 1 AND 30 AND NEW.current_day<>2
 AND (NEW.current_day<>3 OR NEW.employment_state->>'hiredDay'='2') THEN
   IF EXISTS(SELECT 1 FROM public.playthrough_expenses e WHERE e.playthrough_id=NEW.playthrough_id AND e.due_day=NEW.current_day)
   THEN RETURN NEW; END IF;
   SELECT EXISTS(SELECT 1 FROM public.scenario_library_metadata m WHERE m.version_id=NEW.version_id) INTO library_edition;
   IF library_edition THEN
     SELECT s.scenario_id INTO selected_id
     FROM public.scenarios s JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
     JOIN public.content_versions v USING(version_id)
     WHERE s.version_id=NEW.version_id AND s.persona_intent=NEW.persona_id
       AND v.status='published' AND v.published_at IS NOT NULL AND m.enabled AND m.engine='ordinary'
       AND (NOT m.requires_employment OR NEW.current_job_id IS NOT NULL)
       AND ((s.schedule_type='scheduled' AND s.default_day=NEW.current_day)
         OR (s.schedule_type='non_scheduled' AND m.library_key<>'D005'))
       AND NOT EXISTS(SELECT 1 FROM public.player_responses pr JOIN public.choices c ON c.choice_id=pr.choice_id
         WHERE pr.playthrough_id=NEW.playthrough_id AND c.scenario_id=s.scenario_id AND pr.version_id=NEW.version_id)
     ORDER BY (s.schedule_type='scheduled') DESC,md5(NEW.playthrough_id::text||NEW.current_day::text||s.scenario_id::text)
     LIMIT 1;
     IF selected_id IS NULL THEN RAISE EXCEPTION 'No eligible unused scenario for this day'; END IF;
   ELSE
     SELECT count(*),(array_agg(s.scenario_id))[1] INTO candidates,selected_id
     FROM public.scenarios s JOIN public.content_versions v ON v.version_id=s.version_id
     WHERE s.version_id=NEW.version_id AND s.persona_intent=NEW.persona_id
       AND s.schedule_type='scheduled' AND s.default_day=NEW.current_day
       AND v.status='published' AND v.published_at IS NOT NULL;
     IF candidates>1 THEN RAISE EXCEPTION 'Multiple scheduled scenarios for this persona/day'; END IF;
   END IF;
   NEW.current_scenario_id:=selected_id;
 END IF;
 RETURN NEW;
END $$;
$old$;
  PERFORM public.submit_employment_action(run.playthrough_id,req,(run.employment_state->>'revision')::integer,'{"type":"continue"}');
  RAISE EXCEPTION 'Expected original Day 1 rejection';
 EXCEPTION WHEN raise_exception THEN
  ASSERT SQLERRM='No eligible unused scenario for this day',SQLERRM;
 END;
 -- Subtransaction restores corrected trigger after reproducing old rejection.
 result:=public.submit_employment_action(run.playthrough_id,req,(run.employment_state->>'revision')::integer,'{"type":"continue"}');
 ASSERT result->'run'->'employment_state'->>'stage'='day';
 ASSERT result->'run'->>'current_scenario_id' IS NULL,'Existing placeholder must be reachable';
 ASSERT result=public.submit_employment_action(run.playthrough_id,req,(run.employment_state->>'revision')::integer,'{"type":"continue"}'),'Retry idempotency';
 ASSERT bills=(SELECT count(*) FROM public.playthrough_expenses WHERE playthrough_id=run.playthrough_id);
 ASSERT result->'run'->>'version_id'=run.version_id::text;
 -- Existing copied scheduled cards remain eligible after adding metadata elsewhere.
 ASSERT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(run.version_id,run.persona_id,4,false)), 'Copied Day 4 remains eligible';
 ASSERT NOT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(run.version_id,run.persona_id,1,false)), 'Unassigned D061 is not made global';
 run_id:=run.playthrough_id;
 FOR i IN 1..160 LOOP
  SELECT * INTO run FROM public.playthroughs WHERE playthrough_id=run_id;
  EXIT WHEN run.status<>'active';
  IF run.employment_state->>'stage'='day' THEN
   FOR bid IN SELECT playthrough_expense_id FROM public.playthrough_expenses
    WHERE playthrough_id=run_id AND due_day=run.current_day AND paid_at IS NULL AND ignored_at IS NULL LOOP
    PERFORM public.ignore_bill(run_id,bid);
   END LOOP;
   IF run.current_scenario_id IS NOT NULL THEN
    SELECT choice_id INTO bid FROM public.choices WHERE scenario_id=run.current_scenario_id AND NOT requires_cac ORDER BY upfront_cost,balance_change DESC LIMIT 1;
    PERFORM public.submit_scenario_decision(run_id,run.current_scenario_id,bid);
   END IF;
  END IF;
  action:=CASE run.employment_state->>'stage'
   WHEN 'interview' THEN '{"type":"interview","choice":"current"}'::jsonb
   WHEN 'reapply' THEN (SELECT jsonb_build_object('type','apply','jobId',job_id) FROM public.jobs
    WHERE version_id=run.version_id AND is_active AND is_approved AND NOT needs_english_skills AND NOT needs_computer_skills
    AND job_id::text<>run.employment_state->>'initialTargetId' LIMIT 1)
   ELSE '{"type":"continue"}'::jsonb END;
  PERFORM public.submit_employment_action(run_id,gen_random_uuid(),(run.employment_state->>'revision')::integer,action);
 END LOOP;
 SELECT * INTO run FROM public.playthroughs WHERE playthrough_id=run_id;
 ASSERT run.status='completed' AND run.current_day=30,'Existing published CMS run completes through ordinary scenarios, bills and employment';
 SELECT user_id INTO staff FROM public.cac_staff WHERE active LIMIT 1;
 PERFORM set_config('request.jwt.claim.sub',staff::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',staff,'role','authenticated')::text,true);
 draft:=public.cms_create_draft(run.version_id,'Routing regression',gen_random_uuid());
 report:=public.cms_publication_preflight(draft);
 ASSERT (report->>'can_publish')::boolean,'Unchanged CMS-published source can publish';
 SELECT persona_id INTO p FROM public.personas WHERE version_id=draft AND EXISTS(SELECT 1 FROM public.scenarios WHERE version_id=draft AND persona_intent=personas.persona_id);
 ASSERT (SELECT candidates FROM cms_private.publication_route(draft,p,3) WHERE day=4)=
 (SELECT array_agg(scenario_id ORDER BY scenario_id) FROM public.individual_scenario_candidates(draft,p,4,true));
 SELECT scenario_id INTO sid FROM public.individual_scenario_candidates(draft,p,4,true) LIMIT 1;
 UPDATE public.choices SET response_text='' WHERE scenario_id=sid;
 report:=public.cms_publication_preflight(draft);
 ASSERT NOT (report->>'can_publish')::boolean,'Reachable copied invalid choices must block';
 ASSERT EXISTS(SELECT 1 FROM jsonb_array_elements(report->'findings') f WHERE f->>'code'='SCN-PLAYABLE-CONTENT' AND f->>'severity'='blocker');
 UPDATE public.choices SET response_text='Repaired regression response' WHERE scenario_id=sid;
 -- Metadata restrictions are shared by review and runtime; never broaden NULL persona.
 INSERT INTO public.scenario_library_metadata(scenario_id,version_id,library_key,engine,enabled,requires_employment)
 VALUES(sid,draft,'D998','ordinary',false,true);
 ASSERT NOT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(draft,p,4,true) WHERE scenario_id=sid);
 UPDATE public.scenario_library_metadata SET enabled=true WHERE scenario_id=sid;
 ASSERT NOT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(draft,p,4,false) WHERE scenario_id=sid);
 ASSERT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(draft,p,4,true) WHERE scenario_id=sid);
 UPDATE public.scenario_library_metadata SET engine='bill' WHERE scenario_id=sid;
 ASSERT NOT EXISTS(SELECT 1 FROM public.individual_scenario_candidates(draft,p,4,true) WHERE scenario_id=sid);
 DELETE FROM public.scenario_library_metadata WHERE scenario_id=sid;
 report:=public.cms_publication_preflight(draft);
 ASSERT (report->>'can_publish')::boolean;
 PERFORM public.cms_publish_draft(draft,0,gen_random_uuid(),report->>'validator',report->'heads');
 PERFORM set_config('request.jwt.claim.sub',run.owner_user_id::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',run.owner_user_id,'role','authenticated','is_anonymous',true)::text,true);
 run_id:=public.start_individual_playthrough(p);
 PERFORM public.submit_employment_action(run_id,gen_random_uuid(),0,'{"type":"initialize"}');
 SELECT job_id INTO bid FROM public.jobs WHERE version_id=draft AND is_active AND is_approved AND NOT needs_english_skills AND NOT needs_computer_skills LIMIT 1;
 PERFORM public.submit_employment_action(run_id,gen_random_uuid(),1,jsonb_build_object('type','apply','jobId',bid));
 result:=public.submit_employment_action(run_id,gen_random_uuid(),2,'{"type":"continue"}');
 ASSERT result->'run'->'employment_state'->>'stage'='day';
 ASSERT result->'run'->>'version_id'=draft::text;
 ASSERT result->'run'->>'current_scenario_id' IS NULL;
 RAISE NOTICE 'Original RPC rejection reproduced; corrected Day 1, retry, bill preservation, Day 30 completion, new CMS publication/start, eligibility restrictions and preflight/runtime parity passed';
END $test$;
ROLLBACK;
