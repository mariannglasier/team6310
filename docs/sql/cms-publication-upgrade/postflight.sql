DO $postflight$
BEGIN
  IF NOT EXISTS (
    SELECT FROM cms_publication_upgrade_snapshot s
    WHERE s.initial_live IS NOT NULL
      AND public.get_live_content_version()=s.initial_live
      AND s.editions=(SELECT count(*) FROM public.content_versions)
      AND s.runs=(SELECT count(*) FROM public.playthroughs)
      AND s.groups=(SELECT count(*) FROM public.group_sessions)
      AND s.responses=(SELECT count(*) FROM public.player_responses)
      AND s.charges=(SELECT count(*) FROM public.playthrough_expenses)
      AND s.popups=(SELECT count(*) FROM public.popup_events)
      AND s.popup_instances=(SELECT count(*) FROM popup_private.instances)
      AND s.drafts=(SELECT count(*) FROM cms_private.workspaces)
      AND s.publications=(SELECT count(*) FROM cms_private.publications)
      AND s.connections=(SELECT count(*) FROM cms_private.numerical_associations)
      AND s.bill_days=(SELECT count(*) FROM public.edition_bill_days)
      AND s.images=(SELECT count(*) FROM storage.objects WHERE bucket_id='persona-images')
  ) THEN RAISE EXCEPTION 'CMS publication upgrade failed its preservation check'; END IF;

  IF NOT has_function_privilege('anon','public.get_live_content_version()','EXECUTE')
    OR has_function_privilege('anon','public.cms_set_live_content_version(uuid)','EXECUTE')
    OR has_function_privilege('anon','public.cms_delete_published_edition(uuid,uuid,jsonb,text)','EXECUTE')
    OR position('has_bill_calendar' IN pg_get_functiondef(
      'public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure))=0
    OR position('popup_event_id' IN pg_get_functiondef('cms_private.track_numerical_override()'::regprocedure))=0
  THEN RAISE EXCEPTION 'CMS publication upgrade failed its runtime and access check'; END IF;
END $postflight$;

NOTIFY pgrst,'reload schema';
COMMIT;
SELECT 'Hosted CMS publication upgrade committed' AS result, public.get_live_content_version() AS live_version;
