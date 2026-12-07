BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '90s';

DO $preflight$
BEGIN
  IF current_database() <> 'postgres' OR current_user <> 'postgres'
    OR NOT EXISTS (
      SELECT FROM cms_private.installations
      WHERE installation_id='cms-hosted-install-v1' AND discovery_project='uucneyuspeqpygiucfvr'
    )
  THEN RAISE EXCEPTION 'Use the reviewed hosted project SQL Editor as postgres'; END IF;

  IF (SELECT count(*) FROM cron.job WHERE jobname='refresh-scenario-prices-monthly'
      AND command LIKE '%uucneyuspeqpygiucfvr.supabase.co/functions/v1/refresh-game-data%') <> 1
  THEN RAISE EXCEPTION 'The expected hosted refresh job was not found'; END IF;

  IF EXISTS (SELECT FROM cron.job WHERE active AND command LIKE '%/functions/v1/refresh-game-data%')
    OR EXISTS (
      SELECT FROM cron.job_run_details r JOIN cron.job j USING(jobid)
      WHERE j.jobname='refresh-scenario-prices-monthly' AND r.end_time IS NULL
        AND r.status IN ('starting','running','sending','connecting')
    )
    OR EXISTS (SELECT FROM public.game_data_refresh_runs
      WHERE status='running' AND claimed_at>=clock_timestamp()-interval '15 minutes')
    OR EXISTS (SELECT FROM cms_private.maintenance_capabilities)
  THEN RAISE EXCEPTION 'Pause the hosted refresh and wait for active work to finish'; END IF;

  IF to_regclass('cms_private.live_content_edition') IS NOT NULL
    OR to_regclass('cms_private.edition_delete_permits') IS NOT NULL
    OR to_regprocedure('retention_private.stamp_run()') IS NOT NULL
    OR to_regclass('public.edition_bill_days') IS NULL
    OR to_regclass('public.cac_edition_facts') IS NULL
    OR to_regprocedure('public.cms_read_draft_before_popup_events(uuid)') IS NULL
    OR position('cms-numerical-v2' IN pg_get_functiondef('public.numerical_refresh_state()'::regprocedure))=0
    OR position('popup_events' IN pg_get_functiondef('cms_private.content_row(uuid,text,uuid)'::regprocedure))=0
    OR NOT EXISTS (SELECT FROM storage.buckets WHERE id='persona-images')
  THEN RAISE EXCEPTION 'Hosted CMS starting state differs from the reviewed baseline'; END IF;

  PERFORM pg_advisory_xact_lock(6310,1115);
END $preflight$;

LOCK TABLE public.content_versions, public.playthroughs, public.group_sessions,
  public.player_responses, public.playthrough_expenses, public.popup_events,
  cms_private.workspaces, cms_private.publications, cms_private.numerical_associations,
  public.edition_bill_days IN SHARE ROW EXCLUSIVE MODE;

CREATE TEMP TABLE cms_publication_upgrade_snapshot ON COMMIT DROP AS
SELECT (cms_private.publication_heads()->>'individual')::uuid AS initial_live,
  (SELECT count(*) FROM public.content_versions) AS editions,
  (SELECT count(*) FROM public.playthroughs) AS runs,
  (SELECT count(*) FROM public.group_sessions) AS groups,
  (SELECT count(*) FROM public.player_responses) AS responses,
  (SELECT count(*) FROM public.playthrough_expenses) AS charges,
  (SELECT count(*) FROM public.popup_events) AS popups,
  (SELECT count(*) FROM popup_private.instances) AS popup_instances,
  (SELECT count(*) FROM cms_private.workspaces) AS drafts,
  (SELECT count(*) FROM cms_private.publications) AS publications,
  (SELECT count(*) FROM cms_private.numerical_associations) AS connections,
  (SELECT count(*) FROM public.edition_bill_days) AS bill_days,
  (SELECT count(*) FROM storage.objects WHERE bucket_id='persona-images') AS images;
