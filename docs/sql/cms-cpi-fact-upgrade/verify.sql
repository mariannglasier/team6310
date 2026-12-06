-- Run in a fresh SQL Editor query before and after upgrade.sql.
BEGIN READ ONLY;
SET LOCAL search_path = pg_catalog, public, pg_temp;

WITH markers AS (
  SELECT
    substring(pg_get_functiondef(to_regprocedure('public.publish_scenario_source_edition(jsonb)'))
      FROM 'cms-numerical-v[0-9]+') AS publisher_contract,
    to_regclass('cms_private.latest_numerical_observations') IS NOT NULL AS cache_present,
    to_regprocedure('cms_private.general_cpi_options()') IS NOT NULL AS cpi_present,
    to_regprocedure('public.cms_preview_fact_template(jsonb,text)') IS NOT NULL
      AND to_regprocedure('cms_private.acs_fact_query(jsonb)') IS NOT NULL AS templates_present,
    (SELECT count(*) = 2 FROM pg_attribute
      WHERE attrelid=to_regclass('public.scenario_fact_copy')
      AND attname IN ('fact_source','text_template') AND NOT attisdropped) AS template_columns_present,
    to_regprocedure('public.cms_save_clothing_price(uuid,integer,uuid,text)') IS NOT NULL AS clothing_present,
    (SELECT count(*) FROM unnest(ARRAY['lineage','receipts','choice_order','association_revisions',
      'association_events','numerical_effects','numerical_observations','numerical_operations','provider_observations'])
      AS old(name) WHERE to_regclass('cms_private.'||name) IS NOT NULL) AS old_tables,
    strpos(coalesce(pg_get_functiondef(to_regprocedure('cms_private.remap_popup_event(jsonb,uuid)')),''),
      'pg_temp.cms_copy_map')>0 AS popup_uses_temp_map,
    strpos(coalesce(pg_get_functiondef(to_regprocedure('public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)')),''),
      'cms_private.receipts')>0 AS popup_uses_old_receipts,
    (SELECT count(*)>0 AND bool_and(
      md5(pg_get_functiondef(to_regprocedure(signature))) IS NOT DISTINCT FROM definition_hash)
      FROM cms_private.publication_runtime_contract) AS runtime_hashes_match
)
SELECT CASE
    WHEN publisher_contract='cms-numerical-v2' AND cache_present AND cpi_present
      AND templates_present AND template_columns_present AND clothing_present AND old_tables=0
      AND popup_uses_temp_map AND NOT popup_uses_old_receipts AND runtime_hashes_match
      THEN 'CMS CPI and fact upgrade verified'
    WHEN publisher_contract='cms-numerical-v1' AND NOT cache_present AND NOT cpi_present
      AND NOT templates_present AND NOT template_columns_present AND NOT clothing_present AND old_tables=9
      AND NOT popup_uses_temp_map AND popup_uses_old_receipts AND runtime_hashes_match
      THEN 'Expected pre-upgrade schema'
    ELSE 'STOP: unexpected or partial schema'
  END AS result,
  publisher_contract, runtime_hashes_match,
  (SELECT active FROM cron.job WHERE jobname='refresh-scenario-prices-monthly') AS cron_active,
  (SELECT count(*) FROM public.game_data_refresh_runs WHERE status='running'
    AND claimed_at>=clock_timestamp()-interval '15 minutes') AS fresh_refresh_claims,
  (SELECT count(*) FROM cron.job_run_details r JOIN cron.job j USING(jobid)
    WHERE j.jobname='refresh-scenario-prices-monthly' AND r.end_time IS NULL
    AND r.status IN ('starting','running','sending','connecting')) AS cron_runs_in_progress,
  (SELECT count(*) FROM public.content_versions WHERE status='published') AS published_editions,
  (SELECT count(*) FROM public.playthroughs) AS playthroughs,
  (SELECT count(*) FROM public.group_sessions) AS group_sessions,
  (SELECT count(*) FROM cms_private.workspaces) AS cms_workspaces,
  (SELECT count(*) FROM public.popup_events) AS popup_events
FROM markers;

ROLLBACK;
