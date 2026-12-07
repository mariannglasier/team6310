\set ON_ERROR_STOP on
BEGIN;
DO $$
DECLARE
 staff uuid;
 initial_live uuid := public.get_live_content_version();
 fixture_source uuid;
 source uuid;
 destination uuid;
 successor uuid;
 child_draft uuid;
 player uuid:=gen_random_uuid();
 player_two uuid:=gen_random_uuid();
 run_id uuid:=gen_random_uuid();
 discard_run uuid:=gen_random_uuid();
 active_run uuid;
 group_info jsonb;
 grp uuid;
 participant uuid;
 old_persona uuid;
 other_persona uuid;
 mappings jsonb;
 old_bill uuid;
 original_bill public.playthrough_expenses;
 old_choice uuid;
 old_scenario uuid;
 old_job uuid;
 new_bill uuid;
 bill_occurrence uuid;
 report jsonb;
 review jsonb;
 result jsonb;
BEGIN
 SELECT user_id INTO STRICT staff FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1;
 PERFORM set_config('request.jwt.claim.sub',staff::text,true);
 PERFORM set_config('request.jwt.claim.role','authenticated',true);
 SELECT v.version_id INTO STRICT fixture_source FROM public.content_versions v
 WHERE v.status='published' AND v.published_at IS NOT NULL
   AND EXISTS(SELECT FROM public.persona_expenses e WHERE e.version_id=v.version_id)
   AND EXISTS(SELECT FROM public.choices c WHERE c.version_id=v.version_id)
 ORDER BY v.version_number DESC LIMIT 1;
 source:=public.cms_create_draft(fixture_source,'Source history for deletion test',gen_random_uuid());
 SELECT e.persona_id,e.expense_id INTO STRICT old_persona,old_bill FROM public.persona_expenses e
 WHERE e.version_id=source ORDER BY e.expense_id LIMIT 1;
 SELECT c.choice_id,s.scenario_id INTO STRICT old_choice,old_scenario
 FROM public.choices c JOIN public.scenarios s USING(version_id,scenario_id)
 WHERE c.version_id=source
 ORDER BY c.choice_id LIMIT 1;
 SELECT job_id INTO STRICT old_job FROM public.jobs WHERE version_id=source ORDER BY job_id LIMIT 1;
 UPDATE public.scenarios SET persona_intent=NULL WHERE scenario_id=old_scenario;
 SELECT persona_id INTO STRICT other_persona FROM public.personas WHERE version_id=source AND persona_id<>old_persona LIMIT 1;
 mappings:=jsonb_build_object('personas',jsonb_build_object(other_persona::text,gen_random_uuid()));
 report:=public.cms_publication_preflight(source);
 PERFORM public.cms_publish_draft(source,0,gen_random_uuid(),report->>'validator',report->'heads',true);
 destination:=public.cms_create_draft(source,'Destination history for deletion test',gen_random_uuid());
 report:=public.cms_publication_preflight(destination);
 PERFORM public.cms_publish_draft(destination,0,gen_random_uuid(),report->>'validator',report->'heads');
 child_draft:=public.cms_create_draft(source,'Draft whose source will be deleted',gen_random_uuid());

 SELECT d.expense_id INTO STRICT new_bill FROM public.persona_expenses d JOIN public.persona_expenses s USING(matching_id)
 WHERE s.expense_id=old_bill AND d.version_id=destination;

 INSERT INTO auth.users(id,is_anonymous) VALUES(player,true),(player_two,true);
 PERFORM set_config('request.jwt.claim.sub',player::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',player,'role','authenticated','is_anonymous',true)::text,true);
 run_id:=public.start_individual_playthrough(old_persona);
 SELECT * INTO STRICT original_bill FROM public.playthrough_expenses WHERE playthrough_id=run_id AND expense_id=old_bill LIMIT 1;
 PERFORM set_config('request.jwt.claim.sub',player_two::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',player_two,'role','authenticated','is_anonymous',true)::text,true);
 discard_run:=public.start_individual_playthrough(other_persona);
 INSERT INTO public.player_responses(playthrough_id,choice_id,version_id,balance_change_applied,balance_after,answered_at)
 VALUES(run_id,old_choice,source,-4,96,now()),(discard_run,old_choice,source,-4,96,now());
 UPDATE public.playthroughs SET status='ended' WHERE playthrough_id IN (run_id,discard_run);

 PERFORM set_config('request.jwt.claim.sub',player::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',player,'role','authenticated','is_anonymous',true)::text,true);
 active_run:=public.start_individual_playthrough(old_persona);
 INSERT INTO public.player_responses(playthrough_id,choice_id,version_id,balance_change_applied,balance_after,answered_at)
 VALUES(active_run,old_choice,source,-4,96,now());
 group_info:=public.configure_host_group_session(true,90);
 grp:=(group_info->>'sessionId')::uuid;
 ASSERT grp IS NOT NULL,group_info::text;
 PERFORM set_config('request.jwt.claim.sub',player_two::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',player_two,'role','authenticated','is_anonymous',true)::text,true);
 group_info:=public.join_group_session(group_info->>'joinCode');
 participant:=(group_info->>'participantId')::uuid;
 ASSERT participant IS NOT NULL,group_info::text;
 INSERT INTO public.group_session_questions(session_id,position,scenario_id) VALUES(grp,1,old_scenario);
 INSERT INTO public.group_votes(session_id,scenario_id,participant_id,choice_id) VALUES(grp,old_scenario,participant,old_choice);
 INSERT INTO public.group_job_votes(session_id,participant_id,job_id) VALUES(grp,participant,old_job);
 INSERT INTO public.group_employment_votes(session_id,participant_id,stage,option_id) VALUES(grp,participant,'preparation','skip');
 INSERT INTO group_private.bill_occurrences(session_id,expense_id,due_day,name,principal,late_fee)
 VALUES(grp,old_bill,4,'Original group bill',42,3) RETURNING bill_id INTO bill_occurrence;
 INSERT INTO group_private.bill_votes(session_id,bill_id,participant_id,choice) VALUES(grp,bill_occurrence,participant,'ignore');
 BEGIN
  PERFORM public.cms_review_published_deletion(source,destination,mappings);
  RAISE EXCEPTION 'Nonstaff reviewed historical records';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;

 PERFORM set_config('request.jwt.claim.sub',staff::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',staff,'role','authenticated','is_anonymous',false)::text,true);
 review:=public.cms_review_published_deletion(source,destination,mappings);
 ASSERT (review->>'live')::boolean;
 BEGIN
  PERFORM public.cms_delete_published_edition(source,destination,mappings,review->>'fingerprint');
  RAISE EXCEPTION 'Deleted a Live edition';
 EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'A Live edition%'; END;
 PERFORM public.cms_set_live_content_version(initial_live);
 review:=public.cms_review_published_deletion(source,destination,mappings);
 ASSERT (review->>'open_groups')::integer=1;
 ASSERT (review->>'individual_runs')::integer=3;
 ASSERT (review->>'active_individual_runs_to_discard')::integer=1 AND (review->>'active_runs')::integer=0;
 ASSERT (review->>'groups')::integer=1;
 UPDATE public.group_sessions SET status='closed' WHERE session_id=grp;
 BEGIN
  PERFORM public.cms_delete_published_edition(source,destination,mappings,review->>'fingerprint');
  RAISE EXCEPTION 'Accepted stale review';
 EXCEPTION WHEN serialization_failure THEN NULL; END;

 review:=public.cms_review_published_deletion(source,destination,mappings);
 ASSERT (review->>'group_votes')::integer=4;
 ASSERT EXISTS(SELECT FROM jsonb_array_elements(review->'personas') p
  WHERE p->>'id'=other_persona::text AND NOT (p->>'valid')::boolean);
 result:=public.cms_delete_published_edition(source,destination,mappings,review->>'fingerprint');
 ASSERT (result->>'migrated')::integer=1 AND (result->>'discarded')::integer=2;
 ASSERT NOT EXISTS(SELECT FROM public.playthroughs WHERE playthrough_id=active_run);
 ASSERT NOT EXISTS(SELECT FROM public.player_responses WHERE playthrough_id IN (discard_run,active_run));
 ASSERT NOT EXISTS(SELECT FROM public.content_versions WHERE version_id=source);
 ASSERT EXISTS(SELECT FROM cms_private.workspaces WHERE version_id=child_draft AND source_version IS NULL);
 ASSERT EXISTS(SELECT FROM public.playthroughs WHERE playthrough_id=run_id AND version_id=destination AND original_version_id=source);
 ASSERT EXISTS(SELECT FROM public.player_responses WHERE playthrough_id=run_id AND version_id=destination
   AND choice_id<>old_choice AND balance_change_applied=-4 AND balance_after=96);
 ASSERT EXISTS(SELECT FROM public.playthrough_expenses WHERE playthrough_id=run_id AND version_id=destination
   AND expense_id=new_bill AND playthrough_expense_id=original_bill.playthrough_expense_id
   AND amount_due=original_bill.amount_due AND late_fee_amount=original_bill.late_fee_amount AND name_snapshot=original_bill.name_snapshot);
 ASSERT (SELECT count(*)=4 AND bool_and(votes=1 AND total_votes=1)
   FROM cms_private.migrated_group_vote_history WHERE version_id=destination AND original_session_id=grp);
 ASSERT NOT EXISTS(SELECT FROM public.group_sessions WHERE session_id=grp);
 ASSERT EXISTS(SELECT FROM jsonb_array_elements(public.cms_list_publications()) row
   WHERE row->>'version_id'=destination::text AND (row->>'inherited_playthrough_count')::integer=1);

 successor:=public.cms_create_draft(destination,'Second migration destination',gen_random_uuid());
 report:=public.cms_publication_preflight(successor);
 PERFORM public.cms_publish_draft(successor,0,gen_random_uuid(),report->>'validator',report->'heads');
 review:=public.cms_review_published_deletion(destination,successor,'{}');
 ASSERT (review->>'groups')::integer=1;
 PERFORM public.cms_delete_published_edition(destination,successor,'{}',review->>'fingerprint');
 ASSERT EXISTS(SELECT FROM public.playthroughs WHERE playthrough_id=run_id
  AND version_id=successor AND original_version_id=source);
 ASSERT (SELECT count(*)=4 AND bool_and(votes=1 AND total_votes=1)
  FROM cms_private.migrated_group_vote_history WHERE version_id=successor AND original_session_id=grp);
END $$;
ROLLBACK;
