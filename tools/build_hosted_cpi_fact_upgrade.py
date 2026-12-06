"""Render the hosted popup/CMS upgrade from the existing migration bodies."""
import argparse
import hashlib
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "docs/sql/cms-cpi-fact-upgrade/upgrade.sql"
VERSIONS = (
    "20261201000000", "20261202000000",
    "20261203000000", "20261203000100", "20261203000200", "20261203000300",
    "20261204000000", "20261204040100", "20261204040200", "20261204040300",
    "20261204040400", "20261204040500", "20261204040600",
    "20261205000000", "20261205000100",
)

PREFLIGHT = """-- Hosted CMS CPI and fact-template upgrade. Run the entire file once.
-- See README.md beside this file. The original CMS installer stays unchanged.
-- Route reuse and Popup Events are already present on this hosted baseline.
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '50s';
SET LOCAL search_path = pg_catalog, public, pg_temp;

DO $upgrade_preflight$
DECLARE
  relation record;
  drift text;
BEGIN
  IF current_database() <> 'postgres' OR current_user <> 'postgres' THEN
    RAISE EXCEPTION 'CMS-UPGRADE: use the intended project SQL Editor as postgres';
  END IF;
  -- Check the schedule without attempting to LOCK the extension-owned table.
  IF (SELECT count(*) FROM cron.job WHERE jobname='refresh-scenario-prices-monthly'
      AND command LIKE '%uucneyuspeqpygiucfvr.supabase.co/functions/v1/refresh-game-data%') <> 1 THEN
    RAISE EXCEPTION 'CMS-UPGRADE: the expected hosted refresh schedule was not found';
  END IF;
  IF EXISTS (SELECT FROM cron.job WHERE active AND
      (jobname='refresh-scenario-prices-monthly' OR command LIKE '%/functions/v1/refresh-game-data%')) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: pause the refresh schedule first';
  END IF;
  IF EXISTS (SELECT FROM cron.job_run_details r JOIN cron.job j USING(jobid)
      WHERE j.jobname='refresh-scenario-prices-monthly'
      AND r.end_time IS NULL AND r.status IN ('starting','running','sending','connecting')) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: the refresh Cron invocation is still running';
  END IF;

  IF to_regclass('cms_private.installations') IS NULL THEN
    RAISE EXCEPTION 'CMS-UPGRADE: the original CMS installation is missing';
  END IF;
  IF NOT EXISTS (SELECT FROM cms_private.installations
      WHERE installation_id='cms-hosted-install-v1' AND discovery_project='uucneyuspeqpygiucfvr') THEN
    RAISE EXCEPTION 'CMS-UPGRADE: the expected installer receipt was not found';
  END IF;
  IF NOT EXISTS (SELECT FROM supabase_migrations.schema_migrations WHERE version='20261204031123')
    OR to_regclass('public.popup_events') IS NULL
    OR to_regclass('popup_private.instances') IS NULL
    OR to_regprocedure('cms_private.publication_events(uuid,jsonb)') IS NULL
    OR strpos(coalesce(pg_get_functiondef(to_regprocedure('cms_private.content_preflight(uuid)')),''),
      'jsonb_to_recordset(event_snapshot)')=0
    OR to_regprocedure('public.cms_fact_observation_preview(uuid,uuid,text)') IS NULL
    OR strpos(coalesce(pg_get_functiondef(to_regprocedure('public.publish_scenario_source_edition(jsonb)')),''),
      'cms-numerical-v1')=0
    OR strpos(coalesce(pg_get_functiondef(to_regprocedure('cms_private.remap_popup_event(jsonb,uuid)')),''),
      'cms_private.lineage')=0
    OR strpos(coalesce(pg_get_functiondef(to_regprocedure('public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)')),''),
      'cms_private.receipts')=0
    OR to_regclass('cms_private.latest_numerical_observations') IS NOT NULL
    OR to_regprocedure('public.cms_save_clothing_price(uuid,integer,uuid,text)') IS NOT NULL
    OR to_regprocedure('public.cms_preview_fact_template(jsonb,text)') IS NOT NULL
    OR EXISTS (SELECT FROM pg_attribute WHERE attrelid='public.scenario_fact_copy'::regclass
      AND attname IN ('fact_source','text_template') AND NOT attisdropped) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: unexpected starting schema or upgrade already applied';
  END IF;

  -- Serialize against the existing publisher and stabilize the preservation comparison.
  PERFORM pg_advisory_xact_lock(6310,1115);
  FOR relation IN
    SELECT n.nspname,c.relname FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE c.relkind IN ('r','p') AND n.nspname IN ('public','group_private','popup_private','cms_private','supabase_migrations')
    ORDER BY c.oid
  LOOP
    EXECUTE format('LOCK TABLE %I.%I IN SHARE ROW EXCLUSIVE MODE',relation.nspname,relation.relname);
  END LOOP;
  IF EXISTS (SELECT FROM public.game_data_refresh_runs WHERE status='running'
      AND claimed_at>=clock_timestamp()-interval '15 minutes')
    OR EXISTS (SELECT FROM cms_private.maintenance_capabilities) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: pending refresh work; verify the old worker has stopped';
  END IF;
  SELECT string_agg(signature,', ' ORDER BY signature) INTO drift
  FROM cms_private.publication_runtime_contract
  WHERE md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash;
  IF drift IS NOT NULL THEN
    RAISE EXCEPTION 'CMS-UPGRADE: installed runtime has drifted: %', drift;
  END IF;
  -- This artifact was prepared with no existing numeric connections or accepted/effect records.
  -- Fail if new records appeared rather than discarding or converting unreviewed history.
  IF EXISTS (SELECT FROM cms_private.numerical_associations)
    OR EXISTS (SELECT FROM cms_private.provider_observations)
    OR EXISTS (SELECT FROM cms_private.numerical_operations)
    OR EXISTS (SELECT FROM cms_private.numerical_observations)
    OR EXISTS (SELECT FROM cms_private.numerical_effects) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: hosted numerical records appeared since the audit; review them first';
  END IF;
END $upgrade_preflight$;

CREATE TEMP TABLE cms_upgrade_before (
  qualified_name text PRIMARY KEY,
  ignore_columns text[] NOT NULL,
  fingerprint text NOT NULL
) ON COMMIT DROP;

CREATE FUNCTION pg_temp.cms_upgrade_fingerprint(name text, ignored text[]) RETURNS text
LANGUAGE plpgsql SET search_path='' AS $fingerprint$
DECLARE result text;
BEGIN
  EXECUTE format(
    'SELECT md5(coalesce(string_agg(hash,'','' ORDER BY hash),'''')) FROM
     (SELECT md5((to_jsonb(row_data)-$1)::text) AS hash FROM %s AS row_data) rows', name
  ) INTO result USING ignored;
  RETURN result;
END $fingerprint$;

-- All application rows plus retained CMS records. Only the new nullable fact
-- columns and new workspace metadata are omitted from the before/after comparison.
INSERT INTO pg_temp.cms_upgrade_before
SELECT qualified_name, ignored, pg_temp.cms_upgrade_fingerprint(qualified_name,ignored)
FROM (
  SELECT format('%I.%I',n.nspname,c.relname) AS qualified_name,
    CASE
      WHEN n.nspname='public' AND c.relname='scenario_fact_copy' THEN ARRAY['fact_source','text_template']
      WHEN n.nspname='cms_private' AND c.relname='workspaces' THEN ARRAY['fact_source_scenarios','numerical_payload_fingerprint']
      ELSE ARRAY[]::text[]
    END AS ignored
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
  WHERE c.relkind='r' AND (n.nspname IN ('public','group_private','popup_private','supabase_migrations')
    OR (n.nspname='cms_private' AND c.relname IN ('workspaces','publications','installations','numerical_associations')))
) AS preserved;
"""

POSTFLIGHT = """DO $upgrade_postflight$
DECLARE
  changed text;
BEGIN
  SELECT string_agg(qualified_name,', ' ORDER BY qualified_name) INTO changed
  FROM pg_temp.cms_upgrade_before
  WHERE fingerprint IS DISTINCT FROM pg_temp.cms_upgrade_fingerprint(qualified_name,ignore_columns);
  IF changed IS NOT NULL THEN
    RAISE EXCEPTION 'CMS-UPGRADE: unexpected row changes in %', changed;
  END IF;
  IF EXISTS (SELECT FROM cms_private.publication_runtime_contract
      WHERE md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash)
    OR strpos(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure),'cms-numerical-v2')=0
    OR to_regclass('cms_private.latest_numerical_observations') IS NULL
    OR jsonb_array_length(cms_private.general_cpi_options())<>16
    OR to_regprocedure('public.cms_preview_fact_template(jsonb,text)') IS NULL
    OR to_regprocedure('cms_private.acs_fact_query(jsonb)') IS NULL
    OR strpos(pg_get_functiondef('cms_private.remap_popup_event(jsonb,uuid)'::regprocedure),'pg_temp.cms_copy_map')=0
    OR strpos(pg_get_functiondef('public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)'::regprocedure),'cms_private.receipts')<>0
    OR EXISTS (SELECT FROM unnest(ARRAY['lineage','receipts','choice_order','association_revisions',
      'association_events','numerical_effects','numerical_observations','numerical_operations','provider_observations'])
      AS old(name) WHERE to_regclass('cms_private.'||name) IS NOT NULL) THEN
    RAISE EXCEPTION 'CMS-UPGRADE: final schema or protected runtime mismatch';
  END IF;
  IF has_function_privilege('anon','public.cms_preview_fact_template(jsonb,text)','EXECUTE')
    OR NOT has_function_privilege('authenticated','public.cms_preview_fact_template(jsonb,text)','EXECUTE')
    OR has_function_privilege('authenticated','public.record_acs_fact_reading(jsonb,integer,numeric,jsonb)','EXECUTE')
    OR NOT has_function_privilege('service_role','public.record_acs_fact_reading(jsonb,integer,numeric,jsonb)','EXECUTE') THEN
    RAISE EXCEPTION 'CMS-UPGRADE: unexpected fact API permissions';
  END IF;
END $upgrade_postflight$;

NOTIFY pgrst,'reload schema';
COMMIT;
SELECT 'CMS CPI and fact upgrade committed' AS result;
"""


def migration_body(version):
    (source,) = (ROOT / "supabase/migrations").glob(f"{version}_*.sql")
    raw = source.read_bytes()
    match = re.fullmatch(r"(?:--[^\n]*\n)*BEGIN;\n(.*)\nCOMMIT;\s*", raw.decode(), re.S)
    if not match:
        raise ValueError(f"Unexpected migration transaction wrapper in {source.name}")
    body = match[1].removesuffix("\nNOTIFY pgrst,'reload schema';").rstrip()
    if version == "20261204000000":
        # The standalone migration drops this replay table at COMMIT. In the
        # combined transaction its triggers must go before their functions.
        body += "\nDROP TABLE pg_temp.evidence_replay;"
    if version == "20261204040200":
        # The hosted installer flattened the draft readers. The popup migration
        # wrapped this reader under a different name than the source chain.
        reader = "public.cms_read_draft_choices(uuid)"
        comment = " -- Preserve CMS-authored order when the published source is itself a CMS edition.\n"
        if body.count(reader) != 2 or body.count(comment) != 1:
            raise ValueError(f"Hosted reader adaptation needs review for {source.name}")
        body = body.replace(reader, "public.cms_read_draft_before_popup_events(uuid)")
        body = body.replace(comment, "")
    return f"-- {source.name} SHA256 {hashlib.sha256(raw).hexdigest()}\n{body}\n"


def render():
    return "\n".join([PREFLIGHT, *(migration_body(version) for version in VERSIONS), POSTFLIGHT])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    expected = render()
    if args.check:
        if OUTPUT.read_text() != expected:
            raise SystemExit(f"Generated SQL differs from {OUTPUT.relative_to(ROOT)}")
    else:
        OUTPUT.write_text(expected)
