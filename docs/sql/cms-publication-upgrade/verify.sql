-- Read-only. Run in the hosted SQL Editor as postgres.
SELECT
  CASE
    WHEN to_regclass('cms_private.live_content_edition') IS NULL
      AND to_regclass('cms_private.edition_delete_permits') IS NULL
      AND to_regprocedure('public.get_live_content_version()') IS NULL
      AND to_regclass('public.edition_bill_days') IS NOT NULL
      AND to_regprocedure('retention_private.stamp_run()') IS NULL
      THEN 'Expected starting schema'
    WHEN to_regclass('cms_private.live_content_edition') IS NOT NULL
      AND to_regclass('cms_private.edition_delete_permits') IS NOT NULL
      AND to_regprocedure('public.get_live_content_version()') IS NOT NULL
      AND to_regprocedure('public.cms_publish_draft(uuid,integer,uuid,text,jsonb,boolean)') IS NOT NULL
      AND to_regprocedure('public.cms_delete_published_edition(uuid,uuid,jsonb,text)') IS NOT NULL
      AND to_regprocedure('cms_private.discard_individual_run_on_edition_deletion(public.playthroughs)') IS NOT NULL
      THEN 'Publication upgrade present'
    ELSE 'Unexpected schema'
  END AS schema_state,
  cms_private.publication_heads() AS selectors,
  (SELECT bool_or(active) FROM cron.job WHERE jobname='refresh-scenario-prices-monthly') AS refresh_enabled,
  (SELECT count(*) FROM public.content_versions) AS editions,
  (SELECT count(*) FROM public.playthroughs) AS runs,
  (SELECT count(*) FROM public.group_sessions) AS group_sessions,
  (SELECT count(*) FROM public.player_responses) AS responses,
  (SELECT count(*) FROM public.playthrough_expenses) AS charges,
  (SELECT count(*) FROM cms_private.workspaces) AS workspaces,
  (SELECT count(*) FROM public.edition_bill_days) AS bill_days,
  (SELECT count(*) FROM public.popup_events) AS popups,
  (SELECT count(*) FROM popup_private.instances) AS popup_instances,
  (SELECT count(*) FROM cms_private.numerical_associations WHERE table_name='popup_events') AS popup_connections,
  (SELECT count(*) FROM storage.objects WHERE bucket_id='persona-images') AS hosted_persona_images;
