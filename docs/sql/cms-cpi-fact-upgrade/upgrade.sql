-- Hosted CMS CPI and fact-template upgrade. Run the entire file once.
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

-- 20261201000000_numerical_clothing_price.sql SHA256 efda27e9b2939f9b205f3628040ab3f570dda091c3ec2642002df51248051a89

CREATE FUNCTION public.cms_save_clothing_price(
  p_version uuid, p_revision integer, p_request uuid, p_amount text
) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  workspace cms_private.workspaces;
  receipt cms_private.receipts;
  payload jsonb := jsonb_build_array('clothing_price', p_revision, p_amount);
  amount numeric;
BEGIN
  PERFORM cms_private.require_staff();
  PERFORM set_config('lock_timeout', '5s', true);
  SELECT * INTO STRICT workspace FROM cms_private.workspaces
  WHERE version_id = p_version FOR UPDATE;

  SELECT * INTO receipt FROM cms_private.receipts
  WHERE version_id = p_version AND request_id = p_request;
  IF FOUND THEN
    IF receipt.actor IS DISTINCT FROM auth.uid() OR receipt.payload IS DISTINCT FROM payload THEN
      RAISE EXCEPTION 'Request reused with different input';
    END IF;
    RETURN (receipt.result #>> '{}')::integer;
  END IF;
  IF p_request IS NULL OR workspace.revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE='40001';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.content_versions
    WHERE version_id = p_version AND cms_managed AND status = 'draft' AND published_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  IF p_amount IS NULL OR p_amount !~ '^[0-9]{1,6}(\.[0-9]{1,2})?$' THEN
    RAISE EXCEPTION 'Enter a positive price below one million dollars with at most two decimal places';
  END IF;
  amount := p_amount::numeric;
  IF amount <= 0 THEN
    RAISE EXCEPTION 'Enter a positive price';
  END IF;

  -- Updating the existing destination uses the regular content and override guards.
  UPDATE public.scenario_edition_prices
  SET clothing_cost = amount WHERE version_id = p_version;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This draft has no interview clothing price';
  END IF;
  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now()
  WHERE version_id = p_version;
  INSERT INTO cms_private.receipts
  VALUES (p_version, p_request, auth.uid(), payload, to_jsonb(p_revision + 1), now());
  RETURN p_revision + 1;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_clothing_price(uuid,integer,uuid,text)
FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_save_clothing_price(uuid,integer,uuid,text) TO authenticated;

-- 20261202000000_numerical_destination_eligibility.sql SHA256 ccccb202dbe10530175178c016da6c99452016740c6174a691587c238064d23b

-- Remove wording-dependent checks without replacing the installed publication
-- lifecycle. Exact anchors make unexpected function versions fail closed.
DO $migration$
DECLARE
  rule record;
  original text;
  revised text;
  publisher constant text := 'public.publish_scenario_source_edition(jsonb)';
  publisher_before text := md5(pg_get_functiondef(to_regprocedure(publisher)));
BEGIN
  IF EXISTS (
    SELECT 1 FROM cms_private.publication_runtime_contract
    WHERE signature = publisher AND definition_hash IS DISTINCT FROM publisher_before
  ) THEN
    RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract';
  END IF;

  FOR rule IN SELECT * FROM (VALUES
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
     $before$coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]'
    OR coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
    OR EXISTS$before$, 'EXISTS'),
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
     $before$(m.library_key='D005' OR sc.title='Time to file taxes')$before$, $after$m.library_key='D005'$after$),
    ('public.cms_numerical_field_review(uuid,text,uuid,text)',
     $before$(m.library_key='D005' OR s.title='Time to file taxes')$before$, $after$m.library_key='D005'$after$),
    ('public.cms_numerical_field_review(uuid,text,uuid,text)',
     $before$     ELSIF coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
        OR coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]' THEN
       reason:='The saved choice or response names a fixed dollar amount. Automatic updates require wording that remains accurate when the value changes.';
$before$, ''),
    ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
     $before$ IF p_tax_copy_approved AND p_table='choices' AND r->>'response_text' ~ '\$[[:space:]]*[0-9]' THEN RAISE EXCEPTION 'Amount-neutral approved response required'; END IF;
$before$, ''),
    ('public.numerical_refresh_state()',
     $before$(a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(v,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]'))$before$,
     $after$a.definition->>'kind'='tax'$after$),
    (publisher,
     $before$(a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(source,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]'))$before$,
     $after$a.definition->>'kind'='tax'$after$)
  ) AS changes(signature, old_text, new_text)
  LOOP
    original := pg_get_functiondef(to_regprocedure(rule.signature));
    revised := replace(original, rule.old_text, rule.new_text);
    IF original IS NULL OR
       (length(original) - length(replace(original, rule.old_text, ''))) <> length(rule.old_text)
    THEN
      RAISE EXCEPTION 'Unexpected numerical function definition: %', rule.signature;
    END IF;
    EXECUTE revised;
  END LOOP;

  -- Publication preflight pins the publisher's exact definition. Advance only
  -- its active runtime pin. Historical installation receipts remain immutable.
  UPDATE cms_private.publication_runtime_contract
  SET definition_hash = md5(pg_get_functiondef(to_regprocedure(publisher)))
  WHERE signature = publisher AND definition_hash = publisher_before;
END $migration$;

-- 20261203000000_numerical_latest_observations.sql SHA256 351aa58356f7fd0cd4167c10234ddc97356e0e32713dedf93c25bbe7da95571e

CREATE TABLE cms_private.latest_numerical_observations (
 query jsonb PRIMARY KEY CHECK (jsonb_typeof(query) = 'object'),
 period text NOT NULL CHECK (period ~ '^[0-9]{4}(-(0[1-9]|1[0-2])(-[0-9]{2})?)?$'),
 fetched_at timestamptz NOT NULL,
 value numeric NOT NULL CHECK (value > 0 AND value < 10000000000),
 unit text NOT NULL CHECK (unit IN ('index', 'hourly', 'monthly_rent', 'monthly_bill', 'dollars')),
 evidence jsonb NOT NULL CHECK (jsonb_typeof(evidence) = 'object')
);
ALTER TABLE cms_private.latest_numerical_observations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON cms_private.latest_numerical_observations FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION cms_private.cache_numerical_reading(
 p_query jsonb, p_period text, p_fetched_at timestamptz,
 p_value numeric, p_unit text, p_evidence jsonb
) RETURNS void LANGUAGE sql SET search_path = '' AS $$
 INSERT INTO cms_private.latest_numerical_observations AS current_reading
 VALUES (p_query, p_period, p_fetched_at, p_value, p_unit, p_evidence)
 ON CONFLICT (query) DO UPDATE SET
   period = excluded.period, fetched_at = excluded.fetched_at,
   value = excluded.value, unit = excluded.unit, evidence = excluded.evidence
 WHERE excluded.period >= current_reading.period
   AND excluded.fetched_at > current_reading.fetched_at;
$$;
REVOKE ALL ON FUNCTION cms_private.cache_numerical_reading(jsonb,text,timestamptz,numeric,text,jsonb)
 FROM PUBLIC, anon, authenticated, service_role;

-- Consume the same provider results that the protected maintenance worker records.
-- Legacy readers remain usable while they are moved to the bounded cache.
CREATE FUNCTION cms_private.cache_refresh_readings()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
 result jsonb := NEW.observation;
 checked timestamptz;
 reading jsonb;
 series text;
 slot text;
 period text;
BEGIN
 IF NEW.provider <> 'simulation-numerical-v1' OR result->>'checkedAt' IS NULL THEN
   RETURN NEW;
 END IF;
 checked := (result->>'checkedAt')::timestamptz;
 FOR series, reading IN SELECT * FROM jsonb_each(coalesce(result->'observations', '{}')) LOOP
   reading := reading->0;
   IF reading->>'period' ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
      AND jsonb_typeof(reading->'value') = 'number'
      AND (reading->>'value')::numeric BETWEEN 0.00000001 AND 1000000000 THEN
     PERFORM cms_private.cache_numerical_reading(
       jsonb_build_object('provider','cpi','series',series), reading->>'period', checked,
       (reading->>'value')::numeric, 'index', reading);
   END IF;
 END LOOP;
 FOR reading IN SELECT value FROM jsonb_array_elements(coalesce(result->'wages','[]')) LOOP
   IF reading->>'sourceStatus' = 'current' AND reading->>'year' ~ '^[0-9]{4}$'
      AND reading->>'socCode' IS NOT NULL AND reading->>'areaCode' IS NOT NULL
      AND jsonb_typeof(reading->'hourly') = 'number'
      AND (reading->>'hourly')::numeric BETWEEN 5 AND 200 THEN
     PERFORM cms_private.cache_numerical_reading(
       jsonb_build_object('provider','wage','soc',reading->>'socCode','area',reading->>'areaCode'),
       reading->>'year', checked, (reading->>'hourly')::numeric, 'hourly', reading);
   END IF;
 END LOOP;
 FOR slot, reading IN SELECT * FROM jsonb_each(coalesce(result->'freshness','{}')) LOOP
   period := reading->>'observationPeriod';
   IF reading->>'status' = 'current' AND period ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
      AND result#>>ARRAY['calculations',slot,'source'] = 'cpi'
      AND reading->>'observationSeries' = result#>>ARRAY['calculations',slot,'series']
      AND jsonb_typeof(result#>ARRAY['values',slot]) = 'number'
      AND (result#>>ARRAY['values',slot])::numeric BETWEEN 0.01 AND 9999999999 THEN
     PERFORM cms_private.cache_numerical_reading(
       jsonb_build_object('provider','cpi-price','calculation',result#>ARRAY['calculations',slot]),
       period, checked, (result#>>ARRAY['values',slot])::numeric, 'dollars', reading);
   END IF;
 END LOOP;
 reading := result#>'{sources,electricity}';
 IF reading->>'period' ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'
    AND jsonb_typeof(reading->'amount') = 'number'
    AND (reading->>'amount')::numeric BETWEEN 0.01 AND 9999999999 THEN
   PERFORM cms_private.cache_numerical_reading(
     '{"provider":"eia","state":"GA","sector":"RES"}', reading->>'period', checked,
     (reading->>'amount')::numeric, 'monthly_bill', reading);
 END IF;
 reading := result#>'{sources,rentcast}';
 SELECT CASE WHEN bool_and(value ~ '^[0-9]{4}-(0[1-9]|1[0-2])(-[0-9]{2}($|T)|$)')
             THEN min(left(value,10)) END
 INTO period FROM jsonb_each_text(coalesce(reading->'observationDates','{}'));
 FOR slot, reading IN SELECT * FROM jsonb_each(coalesce(result#>'{sources,rentcast,rents}','{}')) LOOP
   IF period ~ '^[0-9]{4}-(0[1-9]|1[0-2])(-[0-9]{2})?$'
      AND jsonb_typeof(reading) = 'number'
      AND reading::numeric BETWEEN 0.01 AND 9999999999
      AND result#>ARRAY['rentProfiles',slot] IS NOT NULL AND result->'rentZipCodes' IS NOT NULL THEN
     PERFORM cms_private.cache_numerical_reading(
       jsonb_build_object('provider','rentcast','household',result#>ARRAY['rentProfiles',slot],
         'zipCodes',result->'rentZipCodes'), period, checked, reading::numeric, 'monthly_rent',
       result#>'{sources,rentcast}' - 'rents');
   END IF;
 END LOOP;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.cache_refresh_readings() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER cache_refresh_readings AFTER INSERT ON cms_private.provider_observations
 FOR EACH ROW EXECUTE FUNCTION cms_private.cache_refresh_readings();

CREATE FUNCTION cms_private.cached_calculation_results(p_options jsonb)
RETURNS jsonb LANGUAGE sql STABLE SET search_path = '' AS $$
 SELECT coalesce(jsonb_object_agg(option->>'key', jsonb_build_object(
    'cents', round(r.value * 100, 0) * coalesce((option#>>'{definition,sign}')::integer, 1),
    'period', r.period, 'recorded_at', r.fetched_at)), '{}')
 FROM jsonb_array_elements(p_options) option
 JOIN cms_private.latest_numerical_observations r ON r.query = CASE
   WHEN option#>>'{definition,kind}' = 'wage' THEN jsonb_build_object(
     'provider','wage','soc',option#>>'{definition,soc}','area',option#>>'{definition,area}')
   WHEN option#>>'{definition,kind}' = 'rent' THEN
     jsonb_build_object('provider','rentcast') || (option#>'{definition,calculation}')
   WHEN option#>>'{definition,calculation,source}' = 'eia' THEN
     '{"provider":"eia","state":"GA","sector":"RES"}'::jsonb
   WHEN option#>>'{definition,calculation,source}' = 'cpi' THEN
     jsonb_build_object('provider','cpi-price','calculation',option#>'{definition,calculation}')
 END;
$$;
REVOKE ALL ON FUNCTION cms_private.cached_calculation_results(jsonb) FROM PUBLIC, anon, authenticated, service_role;

-- Keep one browser request per panel and preserve the installed evidence read model.
ALTER FUNCTION public.cms_numerical_field_details(uuid,text,uuid,text) SET SCHEMA cms_private;
REVOKE ALL ON FUNCTION cms_private.cms_numerical_field_details(uuid,text,uuid,text)
 FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.cms_numerical_field_details(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE details jsonb;
BEGIN
 PERFORM cms_private.require_staff();
 details := cms_private.cms_numerical_field_details(p_version,p_table,p_row,p_column);
 RETURN details || jsonb_build_object('cached_results',
   cms_private.cached_calculation_results(cms_private.staff_calculations(p_version,p_table,p_row,p_column)));
END $$;
REVOKE ALL ON FUNCTION public.cms_numerical_field_details(uuid,text,uuid,text)
 FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cms_numerical_field_details(uuid,text,uuid,text) TO authenticated;

NOTIFY pgrst, 'reload schema';

-- 20261203000100_general_cpi_connections.sql SHA256 401c00ec1c62f7fda18f775a07968ec67479f98c30fac6ab47a61be468237d32

CREATE FUNCTION cms_private.general_cpi_definition() RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT '{"contract":"numerical-provider-v1","kind":"general-cpi","key":"general-cpi","calculation":{"series":"CUUR0000SA0","source":"cpi"}}'::jsonb
$$;
REVOKE ALL ON FUNCTION cms_private.general_cpi_definition() FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION cms_private.general_cpi_anchor(p_amount numeric) RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT jsonb_build_object('price_cents',p_amount*100,'index',r.value,'period',r.period)
 FROM (SELECT 1) seed LEFT JOIN cms_private.latest_numerical_observations r
 ON r.query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb
$$;
REVOKE ALL ON FUNCTION cms_private.general_cpi_anchor(numeric) FROM PUBLIC,anon,authenticated,service_role;

-- Published prices remain immutable. A pending CPI anchor may be filled once
-- by the protected publisher, which already holds the publication lock.
DO $migration$
DECLARE r record; d text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;
 FOR r IN SELECT * FROM (VALUES
 ('cms_private.staff_calculations(uuid,text,uuid,text)',
   $old$WHERE item->>'field'=p_column),'[]');$old$,
   $new$WHERE item->>'field'=p_column),'[]') ||
     CASE WHEN destination->>p_column IS NOT NULL AND
          cms_private.publication_money((destination->>p_column)::numeric)
       THEN jsonb_build_array(jsonb_build_object('key','general-cpi','label','General CPI',
         'provider','BLS Consumer Price Index','series','CUUR0000SA0',
         'definition',cms_private.general_cpi_definition()))
       ELSE '[]'::jsonb END;$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$UPDATE cms_private.numerical_associations SET status='paused'$old$,
   $new$UPDATE cms_private.numerical_associations SET status='paused',
     context=CASE WHEN definition=cms_private.general_cpi_definition()
       THEN context || jsonb_build_object('paused_amount',
         cms_private.content_row(p_version,p_table,p_row)->p_column) ELSE context END$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$IF src IS NULL THEN$old$,
   $new$IF src IS NULL AND selected<>cms_private.general_cpi_definition() THEN$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$DECLARE r jsonb; revision bigint;$old$,
   $new$DECLARE r jsonb; revision bigint; anchor jsonb; prior cms_private.numerical_associations;$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$ IF p_definition->>'contract' IS DISTINCT FROM 'numerical-provider-v1'$old$,
   $new$ IF p_definition->>'kind'='tax' OR p_tax_copy_approved THEN RAISE EXCEPTION 'Tax automation is unsupported'; END IF;
 IF p_definition=cms_private.general_cpi_definition() THEN
   IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(cms_private.staff_calculations(p_version,p_table,p_row,p_column)) option
     WHERE option->'definition'=p_definition)
   OR EXISTS (SELECT 1 FROM cms_private.numerical_associations WHERE version_id=p_version AND source_id=p_source AND association_id<>p_association)
   THEN RAISE EXCEPTION 'Invalid General CPI destination or source identity'; END IF;
   SELECT * INTO prior FROM cms_private.numerical_associations
   WHERE version_id=p_version AND association_id=p_association AND table_name=p_table
     AND row_id=p_row AND column_name=p_column AND definition=p_definition;
   IF FOUND AND (prior.status='confirmed' OR
       (prior.status='paused' AND prior.context->'paused_amount'=r->p_column)) THEN
     anchor:=prior.context->'cpi_anchor';
   ELSE
     anchor:=cms_private.general_cpi_anchor((r->>p_column)::numeric);
   END IF;
 ELSIF p_definition->>'contract' IS DISTINCT FROM 'numerical-provider-v1'$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$p_definition,r-'created_at','confirmed'$old$,
   $new$p_definition,(r-'created_at') ||
     CASE WHEN anchor IS NOT NULL THEN jsonb_build_object('cpi_anchor',anchor) ELSE '{}'::jsonb END,'confirmed'$new$),
 ('cms_private.audit_numerical_association()',
   $old$ PERFORM cms_private.require_staff();$old$,
   $new$ IF TG_OP='UPDATE' AND auth.role()='service_role' AND auth.uid() IS NULL
     AND OLD.definition=cms_private.general_cpi_definition()
     AND OLD.context#>>'{cpi_anchor,index}' IS NULL AND NEW.context#>>'{cpi_anchor,index}' IS NOT NULL
     AND to_jsonb(OLD)-'context'=to_jsonb(NEW)-'context'
     AND OLD.context-'cpi_anchor'=NEW.context-'cpi_anchor' THEN RETURN NEW; END IF;
 PERFORM cms_private.require_staff();$new$),
 ('public.publish_scenario_source_edition(jsonb)',
   $old$ cents:=(o->>'value_cents')::bigint;$old$,
   $new$ IF a.definition->>'kind'='tax' THEN CONTINUE; END IF;
 cents:=(o->>'value_cents')::bigint;
 IF a.definition=cms_private.general_cpi_definition() THEN
   DECLARE reading cms_private.latest_numerical_observations; anchor jsonb := a.context->'cpi_anchor';
   BEGIN
     SELECT * INTO reading FROM cms_private.latest_numerical_observations
     WHERE query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb;
     IF NOT FOUND OR jsonb_build_object('period',reading.period,'value',reading.value)
        IS DISTINCT FROM o#>'{provenance,general_cpi}' THEN
       RAISE EXCEPTION 'General CPI reading changed' USING ERRCODE='40001';
     END IF;
     IF anchor->>'index' IS NULL THEN
       IF cents IS DISTINCT FROM (anchor->>'price_cents')::numeric THEN RAISE EXCEPTION 'Invalid CPI anchor price'; END IF;
       UPDATE cms_private.numerical_associations
       SET context=jsonb_set(context,'{cpi_anchor}',jsonb_build_object(
         'price_cents',anchor->'price_cents','index',reading.value,'period',reading.period))
       WHERE version_id=source AND association_id=a.association_id;
       CONTINUE;
     END IF;
     IF reading.period < anchor->>'period' OR
        cents IS DISTINCT FROM round((anchor->>'price_cents')::numeric * reading.value / (anchor->>'index')::numeric)
     THEN RAISE EXCEPTION 'Invalid General CPI projection'; END IF;
   END;
 END IF;$new$)
 ) AS patch(signature, before_text, after_text) LOOP
   d:=pg_get_functiondef(to_regprocedure(r.signature));
   IF d IS NULL OR length(d)-length(replace(d,r.before_text,''))<>length(r.before_text)
   THEN RAISE EXCEPTION 'General CPI implementation drift: %',r.signature; END IF;
   EXECUTE replace(d,r.before_text,r.after_text);
 END LOOP;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

-- 20261203000200_numerical_explicit_pause.sql SHA256 4c33a1f2c172db3e0265168e2575bcddf7cea42cef94e8a985b170eb12ee308b

DO $migration$
DECLARE
  signature regprocedure := 'cms_private.track_numerical_override()'::regprocedure;
  original text := pg_get_functiondef(signature);
  old_check constant text := $old$IF old_row->a.column_name IS DISTINCT FROM new_row->a.column_name THEN UPDATE cms_private.numerical_associations SET overridden=true WHERE version_id=a.version_id AND association_id=a.association_id; END IF;$old$;
  new_check constant text := $new$IF a.status='confirmed' AND old_row->a.column_name IS DISTINCT FROM new_row->a.column_name THEN
   RAISE EXCEPTION 'Pause automatic updates before editing this amount' USING ERRCODE='22023';
  END IF;$new$;
BEGIN
  IF length(original) - length(replace(original, old_check, '')) <> length(old_check) THEN
    RAISE EXCEPTION 'Unexpected numerical amount guard definition';
  END IF;
  EXECUTE replace(original, old_check, new_check);
END $migration$;

-- This is a storage migration, so the converted flags do not represent staff actions.
ALTER TABLE cms_private.numerical_associations DISABLE TRIGGER association_audit;
CREATE TEMP TABLE converted_numerical_versions ON COMMIT DROP AS
WITH converted AS (
  UPDATE cms_private.numerical_associations
  SET status = CASE WHEN status = 'confirmed' THEN 'paused' ELSE status END,
      overridden = false
  WHERE overridden
  RETURNING version_id
)
SELECT DISTINCT version_id FROM converted;
ALTER TABLE cms_private.numerical_associations ENABLE TRIGGER association_audit;

INSERT INTO cms_private.association_revisions AS revisions(version_id,revision)
SELECT version_id,1 FROM converted_numerical_versions
ON CONFLICT(version_id) DO UPDATE SET revision=revisions.revision+1;

UPDATE cms_private.workspaces w SET revision=w.revision+1
FROM converted_numerical_versions converted, public.content_versions edition
WHERE w.version_id=converted.version_id AND edition.version_id=w.version_id
  AND edition.status='draft' AND edition.published_at IS NULL;

-- 20261203000300_numerical_publication_fingerprint.sql SHA256 06af1ae9f5f96d465266ddbe7e0ed1728943f23f0e47037e771d9af7d813f712

ALTER TABLE cms_private.workspaces ADD COLUMN numerical_payload_fingerprint text;
CREATE UNIQUE INDEX cms_numerical_publication_request ON cms_private.workspaces(request_id)
 WHERE numerical_payload_fingerprint IS NOT NULL;

CREATE FUNCTION cms_private.numerical_configuration_fingerprint(p_version uuid) RETURNS text
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT md5(coalesce(jsonb_agg(jsonb_build_array(
   a.association_id,a.table_name,a.row_id,a.column_name,a.source_id,a.definition,
   a.status,a.overridden,a.context->'cpi_anchor',a.context->'accepted_wage_year',
   CASE WHEN a.status='confirmed' THEN cms_private.content_row(p_version,a.table_name,a.row_id)->a.column_name END
 ) ORDER BY a.association_id),'[]')::text)
 FROM cms_private.numerical_associations a WHERE a.version_id=p_version
$$;
REVOKE ALL ON FUNCTION cms_private.numerical_configuration_fingerprint(uuid)
 FROM PUBLIC,anon,authenticated,service_role;

-- Replace the transport and retry checks in the protected publisher. Changed
-- publications still feed the existing evidence readers during the transition.
DO $migration$
DECLARE rule record; body text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 FOR rule IN SELECT * FROM (VALUES
 ('public.numerical_refresh_state()',
  $old$'contract','cms-numerical-v1'$old$,
  $new$'contract','cms-numerical-v2','configuration_fingerprint',cms_private.numerical_configuration_fingerprint(v)$new$),
 ('public.numerical_refresh_state()',
  $old$THEN cms_private.minimum_wage_year(v,a.source_id,a.definition) END$old$,
  $new$THEN greatest(cms_private.minimum_wage_year(v,a.source_id,a.definition),(a.context->>'accepted_wage_year')::integer) END$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
  $old$definition=excluded.definition,context=excluded.context,status='confirmed'$old$,
  $new$definition=excluded.definition,context=excluded.context ||
   CASE WHEN numerical_associations.source_id=excluded.source_id
     AND numerical_associations.definition=excluded.definition
     AND numerical_associations.context ? 'accepted_wage_year'
   THEN jsonb_build_object('accepted_wage_year',numerical_associations.context->'accepted_wage_year')
   ELSE '{}'::jsonb END,status='confirmed'$new$),
 ('cms_private.audit_numerical_association()',
  $old$ PERFORM cms_private.require_staff();$old$,
  $new$ IF TG_OP='UPDATE' AND auth.role()='service_role' AND auth.uid() IS NULL
   AND OLD.definition->>'kind'='wage'
   AND to_jsonb(OLD)-'context'=to_jsonb(NEW)-'context'
   AND OLD.context-'accepted_wage_year'=NEW.context-'accepted_wage_year'
   AND (NEW.context->>'accepted_wage_year')::integer > coalesce((OLD.context->>'accepted_wage_year')::integer,0)
 THEN RETURN NEW; END IF;
 PERFORM cms_private.require_staff();$new$),
 (publisher::text,
  $old$prior cms_private.numerical_operations;$old$,
  $new$prior cms_private.numerical_operations; receipt_version uuid; receipt_fingerprint text;$new$),
 (publisher::text,
  $old$IF p_catalog->>'contract' IS DISTINCT FROM 'cms-numerical-v1' OR jsonb_typeof(p_catalog->'observations') IS DISTINCT FROM 'array'
 OR p_catalog-ARRAY['contract','request_id','source_version','association_revision','observations']<>'{}'$old$,
  $new$IF p_catalog->>'contract' IS DISTINCT FROM 'cms-numerical-v2' OR jsonb_typeof(p_catalog->'observations') IS DISTINCT FROM 'array'
 OR (p_catalog->>'configuration_fingerprint' ~ '^[0-9a-f]{32}$') IS NOT TRUE
 OR p_catalog-ARRAY['contract','request_id','source_version','configuration_fingerprint','observations']<>'{}'$new$),
 (publisher::text,
  $old$ SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;$old$,
  $new$ SELECT version_id,numerical_payload_fingerprint INTO receipt_version,receipt_fingerprint
 FROM cms_private.workspaces WHERE request_id=operation AND numerical_payload_fingerprint IS NOT NULL;
 IF FOUND THEN
   IF receipt_fingerprint IS DISTINCT FROM md5(p_catalog::text) THEN
     RAISE EXCEPTION 'Operation identity reused with different input';
   END IF;
   RETURN receipt_version;
 END IF;
 SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;$new$),
 (publisher::text,
  $old$(p_catalog->>'association_revision')::bigint IS DISTINCT FROM coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=source),0)$old$,
  $new$p_catalog->>'configuration_fingerprint' IS DISTINCT FROM cms_private.numerical_configuration_fingerprint(source)$new$),
 (publisher::text,
  $old$ INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,(o->>'source_id')::uuid,(o->>'value_cents')::bigint,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid AND source_id=(o->>'source_id')::uuid AND value_cents=(o->>'value_cents')::bigint AND provenance=o->'provenance') THEN RAISE EXCEPTION 'Observation identity reused'; END IF;$old$,
  $new$ IF (o->>'observation_id')::uuid IS NULL OR (o->>'source_id')::uuid IS NULL THEN
   RAISE EXCEPTION 'Observation and source identity required';
 END IF;$new$),
 (publisher::text,
  $old$< cms_private.minimum_wage_year(source,a.source_id,a.definition)$old$,
  $new$< greatest(cms_private.minimum_wage_year(source,a.source_id,a.definition),(a.context->>'accepted_wage_year')::integer)$new$),
 (publisher::text,
  $old$ IF before_value*100<>cents THEN changes:=$old$,
  $new$ IF a.definition->>'kind'='wage' AND (o#>>'{provenance,period}')::integer >
       coalesce((a.context->>'accepted_wage_year')::integer,0) THEN
   UPDATE cms_private.numerical_associations SET context=context ||
     jsonb_build_object('accepted_wage_year',(o#>>'{provenance,period}')::integer)
   WHERE version_id=source AND association_id=a.association_id;
 END IF;
 IF before_value*100<>cents THEN
   INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,
     (o->>'source_id')::uuid,cents,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
   IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid
     AND source_id=(o->>'source_id')::uuid AND value_cents=cents AND provenance=o->'provenance') THEN
     RAISE EXCEPTION 'Observation identity reused';
   END IF;
   changes:=$new$),
 (publisher::text,
  $old$ result:=jsonb_build_object('status','unchanged','version_id',source);
 INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,source,p_catalog,result);
 RETURN source; END IF;$old$,
  $new$ RETURN source; END IF;$new$),
 (publisher::text,
  $old$ DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$old$,
  $new$ UPDATE cms_private.workspaces SET numerical_payload_fingerprint=md5(p_catalog::text)
 WHERE version_id=target;
 DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$new$)
 ) AS edits(signature,before_text,after_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(rule.signature));
   IF body IS NULL OR length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text) THEN
     RAISE EXCEPTION 'Numerical publication contract drift: %',rule.signature;
   END IF;
   EXECUTE replace(body,rule.before_text,rule.after_text);
 END LOOP;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

-- 20261204000000_numerical_cached_evidence.sql SHA256 311ff7c1db22e2ac7d05ee9693e6bb53c0a1796d2d06c9463306a49a16f803f7

ALTER TABLE cms_private.latest_numerical_observations
 DROP CONSTRAINT latest_numerical_observations_value_check,
 DROP CONSTRAINT latest_numerical_observations_unit_check,
 ADD CHECK (value >= 0 AND value < 10000000000 AND (value > 0 OR unit='percent')),
 ADD CHECK (unit IN ('index','hourly','monthly_rent','monthly_bill','dollars','percent','persons'));

CREATE FUNCTION cms_private.cache_fact_readings(p_provider text,p_result jsonb,p_checked timestamptz)
RETURNS void LANGUAGE plpgsql SET search_path='' AS $$
DECLARE census jsonb; spec jsonb; metric jsonb; year_text text;
 series text; points jsonb; newest jsonb; prior jsonb;
BEGIN
 census:=CASE WHEN p_provider='census-acs' THEN p_result ELSE p_result#>'{sources,census}' END;
 year_text:=census->>'year';
 IF year_text ~ '^[1-9][0-9]{3}$'
   AND census#>>'{geography,state}'='13' AND census#>>'{geography,place}'='68516'
   AND census#>>'{geography,name}'='Sandy Springs city, Georgia'
   AND census->>'sourceUrl'='https://api.census.gov/data/'||year_text||'/acs/acs5'
   AND census->>'period'=((year_text::integer-4)::text||'–'||year_text)
 THEN
   FOR spec IN SELECT value FROM jsonb_array_elements(cms_private.staff_fact_sources())
     WHERE value->>'key' LIKE 'acs:%' LOOP
     metric:=census#>ARRAY['metrics',spec->>'card'];
     IF jsonb_typeof(metric->'value')='number'
       AND metric->>'table'=split_part(spec->>'key',':',2)
       AND (CASE WHEN spec->>'card'='D032'
         THEN (metric->>'value')::numeric BETWEEN 0.01 AND 20
         ELSE (metric->>'value')::numeric BETWEEN 0 AND 100 END)
     THEN
       PERFORM cms_private.cache_numerical_reading(
         jsonb_build_object('provider','fact','key',spec->>'key'),year_text,p_checked,
         (metric->>'value')::numeric,CASE WHEN spec->>'card'='D032' THEN 'persons' ELSE 'percent' END,
         jsonb_build_object('period',census->>'period','citation',census->>'sourceUrl','metric',metric));
     END IF;
   END LOOP;
 END IF;
 IF p_provider<>'simulation-numerical-v1' THEN RETURN; END IF;
 FOR series,points IN SELECT * FROM jsonb_each(coalesce(p_result->'observations','{}')) LOOP
   IF series !~ '^CUUR[0-9A-Z]+$' OR jsonb_typeof(points)<>'array' THEN CONTINUE; END IF;
   WITH valid AS (
     SELECT point FROM jsonb_array_elements(points) point
     WHERE point->>'period' ~ '^[1-9][0-9]{3}-(0[1-9]|1[0-2])$'
       AND CASE WHEN jsonb_typeof(point->'value')='number'
         THEN (point->>'value')::numeric BETWEEN 0.00000001 AND 1000000000 ELSE false END
   )
   SELECT n.point,b.point INTO newest,prior FROM valid n JOIN valid b
     ON b.point->>'period'=((left(n.point->>'period',4)::integer-1)::text||right(n.point->>'period',3))
   ORDER BY n.point->>'period' DESC LIMIT 1;
   IF FOUND THEN
     PERFORM cms_private.cache_numerical_reading(
       jsonb_build_object('provider','cpi-year-pair','series',series),newest->>'period',p_checked,
       (newest->>'value')::numeric,'index',jsonb_build_object('series',series,'latest',newest,'prior',prior));
   END IF;
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION cms_private.cache_fact_readings(text,jsonb,timestamptz)
 FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION cms_private.cache_fact_refresh()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NEW.provider IN ('census-acs','simulation-numerical-v1') THEN
   PERFORM cms_private.cache_fact_readings(NEW.provider,NEW.observation,
     coalesce((NEW.observation->>'checkedAt')::timestamptz,NEW.recorded_at));
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.cache_fact_refresh() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER cache_fact_refresh AFTER INSERT ON cms_private.provider_observations
 FOR EACH ROW EXECUTE FUNCTION cms_private.cache_fact_refresh();

-- Seed only supported evidence. A simulated run is not a provider reading.
CREATE TEMP TABLE evidence_replay(provider text,observation jsonb,recorded_at timestamptz) ON COMMIT DROP;
CREATE TRIGGER replay_numerical AFTER INSERT ON evidence_replay
 FOR EACH ROW EXECUTE FUNCTION cms_private.cache_refresh_readings();
CREATE TRIGGER replay_facts AFTER INSERT ON evidence_replay
 FOR EACH ROW EXECUTE FUNCTION cms_private.cache_fact_refresh();
INSERT INTO evidence_replay
SELECT p.provider,p.observation,p.recorded_at
FROM cms_private.provider_observations p
LEFT JOIN cms_private.numerical_operations op ON op.operation_id=p.request_id
WHERE p.provider IN ('census-acs','simulation-numerical-v1')
  AND op.result->>'status' IS DISTINCT FROM 'fixture'
  AND NOT (p.observation ? 'fixture')
ORDER BY p.recorded_at;

CREATE OR REPLACE FUNCTION public.cms_fact_observation_preview(p_version uuid,p_scenario uuid,p_role text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
 saved public.scenario_fact_copy;
 published public.scenario_fact_copy;
 source_key text;
 reading cms_private.latest_numerical_observations;
 sample jsonb;
 warning text;
 series text;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_role NOT IN ('general','cac') OR p_role IS NULL THEN RAISE EXCEPTION 'Unsupported scenario fact role'; END IF;
 SELECT * INTO saved FROM public.scenario_fact_copy
 WHERE version_id=p_version AND scenario_id=p_scenario AND fact_role=p_role;
 SELECT f.* INTO published FROM public.content_versions v
 LEFT JOIN cms_private.workspaces w USING(version_id)
 LEFT JOIN cms_private.lineage l ON l.version_id=v.version_id AND l.table_name='scenarios' AND l.draft_id=p_scenario
 JOIN public.scenario_fact_copy f ON f.version_id=CASE WHEN v.status='published' THEN v.version_id ELSE w.source_version END
   AND f.scenario_id=CASE WHEN v.status='published' THEN p_scenario ELSE l.source_id END AND f.fact_role=p_role
 WHERE v.version_id=p_version;
 IF p_role='general' AND EXISTS (SELECT FROM jsonb_array_elements(cms_private.staff_fact_sources()) item
   WHERE item->>'key'=saved.semantic_key) THEN source_key:=saved.semantic_key; END IF;
 IF source_key LIKE 'acs:%' THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=jsonb_build_object('provider','fact','key',source_key);
   IF FOUND THEN
     sample:=jsonb_build_object('unit',reading.unit,'geography','Sandy Springs, Georgia',
       'period',reading.evidence->'period','citation',reading.evidence->'citation','evidence',reading.evidence->'metric');
   END IF;
 ELSIF source_key LIKE 'eia:%' THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query='{"provider":"eia","state":"GA","sector":"RES"}'::jsonb;
   IF FOUND THEN
     sample:=jsonb_build_object('unit','USD per month','geography','Georgia residential electricity customers',
       'period',reading.period,'citation','https://www.eia.gov/electricity/data/browser/','evidence',reading.evidence);
   END IF;
 ELSIF source_key LIKE 'cpi:%' THEN
   series:='CUUR0000'||split_part(source_key,':',2);
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=jsonb_build_object('provider','cpi-year-pair','series',series);
   IF FOUND THEN
     sample:=jsonb_build_object('unit','index points','geography','United States',
       'period',reading.period,'citation','https://data.bls.gov/timeseries/'||series,'evidence',reading.evidence);
   END IF;
 END IF;
 IF source_key IS NULL THEN warning:='This fact has no approved observation mapping.';
 ELSIF sample IS NULL THEN warning:='A compatible observation is currently unavailable.';
 ELSE
   sample:=sample||jsonb_build_object('value',reading.value,'recorded_at',reading.fetched_at);
   warning:='Review the reporting period and evidence before using this observation in a manual editorial change.';
 END IF;
 RETURN jsonb_build_object('published_text',published.display_text,'saved_text',saved.display_text,'sample',sample,'warning',warning);
END $$;
CREATE OR REPLACE FUNCTION public.cms_numerical_field_details(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE
 destination jsonb;
 association cms_private.numerical_associations;
 options jsonb;
 connected jsonb;
 cached jsonb;
 observation jsonb;
 source_evidence jsonb;
 job_context jsonb;
 anchor jsonb;
 reading cms_private.latest_numerical_observations;
BEGIN
 PERFORM cms_private.require_staff();
 IF (p_table,p_column) NOT IN (('choices','balance_change'),('choices','upfront_cost'),
  ('jobs','median_hourly_wage'),('persona_expenses','amount'),('persona_expenses','late_fee_amount'),
  ('scenario_edition_prices','clothing_cost')) OR p_table IS NULL OR p_column IS NULL THEN
   RAISE EXCEPTION 'Unsupported numerical field';
 END IF;
 BEGIN destination:=cms_private.content_row(p_version,p_table,p_row);
 EXCEPTION WHEN no_data_found THEN destination:=NULL;
 END;
 SELECT * INTO association FROM cms_private.numerical_associations
 WHERE version_id=p_version AND table_name=p_table AND row_id=p_row AND column_name=p_column;
 options:=cms_private.staff_calculations(p_version,p_table,p_row,p_column);
 SELECT option INTO connected FROM jsonb_array_elements(options) option
 WHERE option->'definition'=association.definition LIMIT 1;
 cached:=cms_private.cached_calculation_results(options);

 IF EXISTS(SELECT FROM jsonb_array_elements(options) option WHERE option->>'key'='general-cpi') THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb;
   IF FOUND THEN
     anchor:=association.context->'cpi_anchor';
     IF association.definition IS DISTINCT FROM cms_private.general_cpi_definition()
       OR (association.status='paused' AND association.context->'paused_amount' IS DISTINCT FROM destination->p_column)
     THEN anchor:=NULL; END IF;
     cached:=cached||jsonb_build_object('general-cpi',jsonb_build_object('period',reading.period,
       'recorded_at',reading.fetched_at,'cents',CASE WHEN anchor->>'index' IS NULL
       THEN (destination->>p_column)::numeric*100
       ELSE round((anchor->>'price_cents')::numeric*reading.value/(anchor->>'index')::numeric) END));
   END IF;
 END IF;

 observation:=cached->(connected->>'key');
 IF p_table='jobs' AND destination IS NOT NULL THEN
   job_context:=jsonb_build_object('title',destination->>'title','soc',destination->>'soc_code',
     'area',destination->>'area_code','area_name',destination->>'area_name',
     'geography',destination->>'geography_level','hours',destination->'hours_per_week',
     'weekly_gross',destination->'weekly_gross_income','previous',CASE WHEN association.association_id IS NOT NULL
       THEN jsonb_build_object('soc',association.definition->>'soc','area',association.definition->>'area',
         'area_name',association.context->>'area_name','geography',association.context->>'geography_level') END);
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=jsonb_build_object('provider','wage','soc',destination->>'soc_code','area',destination->>'area_code');
   IF NOT FOUND OR reading.period::integer < greatest(
     (destination->>'wage_year')::integer,(association.context->>'accepted_wage_year')::integer,
     cms_private.minimum_wage_year(p_version,association.source_id,association.definition))
   THEN cached:=cached-'wage'; observation:=NULL;
   ELSIF observation IS NOT NULL THEN
     source_evidence:=cms_private.numerical_display_evidence(association.definition,jsonb_build_object(
       'provider','bls-oews','period',reading.period,'source_url',reading.evidence->'sourceUrl',
       'source_observation',reading.evidence->'sourceObservation'),NULL,false,NULL);
   END IF;
 END IF;
 RETURN jsonb_build_object('exists',destination IS NOT NULL,'value',destination->p_column,
   'status',association.status,'overridden',coalesce(association.overridden,false),
   'issue',CASE WHEN association.association_id IS NOT NULL AND connected IS NULL
     THEN 'The saved calculation or context needs review.' END,
   'connected',connected-'definition','calculations',coalesce((
     SELECT jsonb_agg(option-'definition') FROM jsonb_array_elements(options) option),'[]'),
   'cached_results',cached,'wage_context',job_context,'source_evidence',source_evidence,
   'observation',observation,'latest',NULL,'history','[]'::jsonb,'events','[]'::jsonb);
END $$;

-- Keep the older staff entry points on the same protected read model.
CREATE OR REPLACE FUNCTION public.cms_numerical_field(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT public.cms_numerical_field_details(p_version,p_table,p_row,p_column)
$$;
CREATE OR REPLACE FUNCTION public.cms_numerical_field_review(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT public.cms_numerical_field_details(p_version,p_table,p_row,p_column)
$$;
DROP FUNCTION cms_private.cms_numerical_field_details(uuid,text,uuid,text);
DROP TRIGGER association_audit ON cms_private.numerical_associations;
DROP FUNCTION cms_private.audit_numerical_association();
DROP TABLE cms_private.association_events;
DROP TABLE pg_temp.evidence_replay;

-- 20261204040100_retire_numerical_history.sql SHA256 654c68d482f2d0446d2296c60daed29367f108f5d7630732c5598b35fd10b1b6

-- Preserve the reporting floor for each edition's exact wage connection.
UPDATE cms_private.numerical_associations a
SET context=context||jsonb_build_object('accepted_wage_year',
 greatest((context->>'accepted_wage_year')::integer,
   cms_private.minimum_wage_year(a.version_id,a.source_id,a.definition)))
WHERE definition->>'kind'='wage'
 AND cms_private.minimum_wage_year(a.version_id,a.source_id,a.definition) >
   coalesce((context->>'accepted_wage_year')::integer,0);

CREATE OR REPLACE FUNCTION cms_private.minimum_wage_year(p_version uuid,p_source uuid,p_definition jsonb)
RETURNS integer LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT max((context->>'accepted_wage_year')::integer)
 FROM cms_private.numerical_associations
 WHERE version_id=p_version AND source_id=p_source AND definition=p_definition
$$;

DO $migration$
DECLARE
 rule record;
 body text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 -- The existing validated cache extraction becomes an ordinary private helper.
 body:=pg_get_functiondef('cms_private.cache_refresh_readings()'::regprocedure);
 body:=replace(body,'cms_private.cache_refresh_readings()','cms_private.cache_refresh_readings(p_provider text,p_result jsonb)');
 body:=replace(body,'RETURNS trigger','RETURNS void');
 body:=replace(body,'NEW.observation','p_result');
 body:=replace(body,'NEW.provider','p_provider');
 body:=replace(body,'RETURN NEW;','RETURN;');
 EXECUTE body;

 -- Enumerate the explicitly authorized differences from the transaction's
 -- in-memory change set. The full graph comparison still runs before and after publication.
 body:=pg_get_functiondef('cms_private.verify_numerical_graph(jsonb,uuid)'::regprocedure);
 body:=replace(body,'p_target uuid)','p_target uuid, p_changes jsonb)');
 FOR rule IN SELECT * FROM (VALUES
 ($old$SELECT a.row_id,a.column_name,e.after_cents FROM cms_private.numerical_effects e JOIN cms_private.numerical_associations a USING(version_id,association_id) WHERE e.version_id=p_target AND a.table_name=t$old$,
  $new$SELECT a.row_id,a.column_name,(change->>'after')::numeric AS after_cents
 FROM jsonb_array_elements(p_changes) change
 JOIN cms_private.numerical_associations a
 ON a.version_id=p_target AND a.association_id=(change->>'association_id')::uuid
 WHERE a.table_name=t$new$)
 ) AS edit(before_text,after_text) LOOP
   IF length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text)
   THEN RAISE EXCEPTION 'Numerical verification definition drift'; END IF;
   body:=replace(body,rule.before_text,rule.after_text);
 END LOOP;
 EXECUTE body;
 body:=pg_get_functiondef(publisher);
 FOR rule IN SELECT * FROM (VALUES
 ($old$prior cms_private.numerical_operations; $old$, ''),
 ($old$ SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;
 IF FOUND THEN
 IF prior.payload IS DISTINCT FROM p_catalog THEN RAISE EXCEPTION 'Operation identity reused with different input'; END IF;
 RETURN prior.result_version; END IF;$old$, ''),
 ($old$   INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,
     (o->>'source_id')::uuid,cents,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
   IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid
     AND source_id=(o->>'source_id')::uuid AND value_cents=cents AND provenance=o->'provenance') THEN
     RAISE EXCEPTION 'Observation identity reused';
   END IF;$old$, ''),
 ($old$ INSERT INTO cms_private.numerical_effects VALUES(target,a.association_id,(change->>'observation')::uuid,(change->>'before')::bigint,(change->>'after')::bigint);$old$, ''),
 ($old$ INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,target,p_catalog,result||jsonb_build_object('principal','maintenance'));$old$, '')
 ) AS edit(before_text,after_text) LOOP
   IF length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text)
   THEN RAISE EXCEPTION 'Numerical history removal definition drift'; END IF;
   body:=replace(body,rule.before_text,rule.after_text);
 END LOOP;
 IF length(body)-length(replace(body,'verify_numerical_graph(snapshot,target)','')) <>
    2*length('verify_numerical_graph(snapshot,target)') THEN RAISE EXCEPTION 'Graph verification call drift'; END IF;
 EXECUTE replace(body,'verify_numerical_graph(snapshot,target)','verify_numerical_graph(snapshot,target,changes)');
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

REVOKE ALL ON FUNCTION cms_private.cache_refresh_readings(text,jsonb),
 cms_private.verify_numerical_graph(jsonb,uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.record_provider_observation(p_request uuid,p_provider text,p_observation jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_maintenance();
 IF p_request IS NULL OR p_provider IS NULL OR p_provider NOT IN ('census-acs','simulation-numerical-v1')
   OR jsonb_typeof(p_observation) IS DISTINCT FROM 'object'
 THEN RAISE EXCEPTION 'Invalid provider observation'; END IF;
 PERFORM cms_private.cache_refresh_readings(p_provider,p_observation);
 PERFORM cms_private.cache_fact_readings(p_provider,p_observation,
   coalesce((p_observation->>'checkedAt')::timestamptz,clock_timestamp()));
END $$;

DROP FUNCTION cms_private.verify_numerical_graph(jsonb,uuid);
DROP TABLE cms_private.numerical_effects;
DROP TABLE cms_private.numerical_observations;
DROP TABLE cms_private.numerical_operations;
DROP TABLE cms_private.provider_observations;
DROP FUNCTION cms_private.cache_refresh_readings();
DROP FUNCTION cms_private.cache_fact_refresh();

-- 20261204040200_retire_choice_order_and_association_revisions.sql SHA256 6ed84bd49736b8b7630f9f151c56cdcdc99710f3caeffa255964d97b83ca08f4

-- Choice order in the editor now follows the same ID ordering used in play.
-- Numerical v2 locks publication and checks the exact configuration fingerprint.
DO $migration$
DECLARE
 edit record;
 body text;
 signature text;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('public.cms_read_draft_before_popup_events(uuid)',
   $old$ORDER BY coalesce(o.position,0),c.choice_id$old$,$new$ORDER BY c.choice_id$new$),
 ('public.cms_read_draft_before_popup_events(uuid)',
   $old$LEFT JOIN cms_private.choice_order o USING(choice_id) $old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ INSERT INTO cms_private.choice_order VALUES(p_version,cid,pos) ON CONFLICT(choice_id) DO UPDATE SET position=excluded.position;$old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ pos:=pos+1;$old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ pos integer:=0;$old$,''),
 ('cms_private.create_content_draft(uuid,text,uuid)',
   $old$ INSERT INTO cms_private.choice_order(version_id,choice_id,position)
 SELECT v,l.draft_id,o.position FROM cms_private.choice_order o
 JOIN cms_private.lineage l ON l.version_id=v AND l.table_name='choices' AND l.source_id=o.choice_id
 WHERE o.version_id=p_source;$old$,''),
 ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
   $old$ IF EXISTS(
 (SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target)
 EXCEPT ALL SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target)
 UNION ALL
 (SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target EXCEPT ALL
 SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target))) THEN RAISE EXCEPTION 'PRESERVATION: choice order mismatch'; END IF;$old$,''),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$ INSERT INTO cms_private.association_revisions VALUES(p_version,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1 RETURNING association_revisions.revision INTO revision;
 UPDATE cms_private.workspaces SET revision=workspaces.revision+1 WHERE version_id=p_version;$old$,
   $new$ UPDATE cms_private.workspaces SET revision=workspaces.revision+1 WHERE version_id=p_version
 RETURNING workspaces.revision INTO revision;$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$   UPDATE cms_private.association_revisions SET revision=revision+1 WHERE version_id=p_version;$old$,''),
 ('cms_private.track_numerical_override()',
   $old$ IF old_row IS DISTINCT FROM new_row THEN
 INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;
 END IF;$old$,''),
 ('cms_private.invalidate_household_associations()',
   $old$ INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;$old$,''),
 ('cms_private.copy_associations(uuid,uuid)',
   $old$ INSERT INTO cms_private.association_revisions VALUES(p_target,coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_source),0));$old$,''),
 ('cms_private.mark_numerical_destination_missing()',
   $old$ IF FOUND THEN INSERT INTO cms_private.association_revisions VALUES(OLD.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1; END IF;$old$,''),
 ('public.numerical_refresh_state()',
   $old$ 'association_revision',coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=v),0),$old$,''),
 ('public.cms_numerical_associations(uuid)',
   $old$coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_version),0)$old$,
   $new$coalesce((SELECT revision FROM cms_private.workspaces WHERE version_id=p_version),0)$new$)
 ) AS changes(fn,old_text,new_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(edit.fn));
   IF body IS NULL OR length(body)-length(replace(body,edit.old_text,''))<>length(edit.old_text)
   THEN RAISE EXCEPTION 'Choice or numerical configuration contract drift: %',edit.fn; END IF;
   EXECUTE replace(body,edit.old_text,edit.new_text);
 END LOOP;

 FOREACH signature IN ARRAY ARRAY['public.cms_delete_draft(uuid,integer)',
   'public.cms_delete_scenario(uuid,integer,uuid,uuid)','cms_private.copy_content_graph(uuid,uuid,jsonb)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(signature));
   body:=replace(body,$token$'cms_private.choice_order'::regclass,$token$,'');
   body:=replace(body,$token$,'cms_private.choice_order'::regclass$token$,'');
   body:=replace(body,$token$'cms_private.choice_order',$token$,'');
   body:=replace(body,$token$,'cms_private.association_revisions'::regclass$token$,'');
   body:=replace(body,$token$'cms_private.association_revisions',$token$,'');
   body:=replace(body,$token$'choice_order',$token$,'');
   body:=replace(body,$token$'association_revisions',$token$,'');
   EXECUTE body;
 END LOOP;

 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND
     p.prosrc ~ 'cms_private\.(choice_order|association_revisions)\M'
 ) THEN RAISE EXCEPTION 'Legacy choice or association revision table still has live database callers'; END IF;
END $migration$;

DROP TABLE cms_private.choice_order;
DROP TABLE cms_private.association_revisions;

-- 20261204040300_ephemeral_content_copy_map.sql SHA256 b523844d10b3bda9dd1ee3b67786028334d33bbc62e2a258df003dec25c4cd81

-- Only unpublished fact previews need to find their immediate source scenario.
ALTER TABLE cms_private.workspaces
 ADD COLUMN fact_source_scenarios jsonb NOT NULL DEFAULT '{}'::jsonb;
UPDATE cms_private.workspaces w SET fact_source_scenarios=source.scenarios
FROM (
  SELECT l.version_id,jsonb_object_agg(l.draft_id::text,l.source_id) AS scenarios
  FROM cms_private.lineage l JOIN public.content_versions v USING(version_id)
  WHERE l.table_name='scenarios' AND v.status='draft' AND v.published_at IS NULL
  GROUP BY l.version_id
) source WHERE w.version_id=source.version_id;

DO $migration$
DECLARE
 edit record;
 body text;
 function_signature text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 FOR edit IN SELECT * FROM (VALUES
 ('cms_private.copy_content_graph(uuid,uuid,jsonb)',
  $old$ IF EXISTS(SELECT 1 FROM cms_private.lineage WHERE version_id=p_target) THEN
 RAISE EXCEPTION 'COPY-TARGET: destination already copied'; END IF;$old$,
  $new$ -- Intentionally fail if the caller's session already owns this temp name.
 CREATE TEMP TABLE cms_copy_map (
   version_id uuid NOT NULL, table_name text NOT NULL, source_id uuid NOT NULL, draft_id uuid NOT NULL,
   PRIMARY KEY(version_id,table_name,source_id), UNIQUE(version_id,table_name,draft_id)
 ) ON COMMIT DROP;$new$),
 ('cms_private.create_content_draft(uuid,text,uuid)',
  $old$PERFORM cms_private.copy_associations(p_source,v); RETURN v;$old$,
  $new$PERFORM cms_private.copy_associations(p_source,v);
 IF auth.role() IS DISTINCT FROM 'service_role' THEN
   UPDATE cms_private.workspaces SET fact_source_scenarios=coalesce((
     SELECT jsonb_object_agg(draft_id::text,source_id) FROM pg_temp.cms_copy_map
     WHERE version_id=v AND table_name='scenarios'
   ),'{}') WHERE version_id=v;
   DROP TABLE pg_temp.cms_copy_map;
 END IF;
 RETURN v;$new$),
 ('public.cms_fact_observation_preview(uuid,uuid,text)',
  $old$ LEFT JOIN cms_private.lineage l ON l.version_id=v.version_id AND l.table_name='scenarios' AND l.draft_id=p_scenario$old$,''),
 ('public.cms_fact_observation_preview(uuid,uuid,text)',
  $old$ELSE l.source_id END$old$,$new$ELSE (w.fact_source_scenarios->>p_scenario::text)::uuid END$new$),
 ('public.cms_delete_scenario(uuid,integer,uuid,uuid)',
  $old$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;$old$,
  $new$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now(),
 fact_source_scenarios=fact_source_scenarios-p_scenario::text WHERE version_id=p_version;$new$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $old$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=instant WHERE version_id=p_version;$old$,
  $new$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=instant,
 fact_source_scenarios='{}' WHERE version_id=p_version;$new$),
 ('public.publish_scenario_source_edition(jsonb)',
  $old$ DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$old$,
  $new$ DROP TABLE pg_temp.cms_copy_map;
 DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$new$)
 ) AS changes(fn,old_text,new_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(edit.fn));
   IF body IS NULL OR length(body)-length(replace(body,edit.old_text,''))<>length(edit.old_text)
   THEN RAISE EXCEPTION 'Copy mapping contract drift: %',edit.fn; END IF;
   EXECUTE replace(body,edit.old_text,edit.new_text);
 END LOOP;

 FOREACH function_signature IN ARRAY ARRAY['cms_private.copy_content_graph(uuid,uuid,jsonb)',
   'cms_private.copy_associations(uuid,uuid)','cms_private.remap_popup_event(jsonb,uuid)',
   'cms_private.verify_numerical_graph(jsonb,uuid,jsonb)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(function_signature));
   body:=replace(body,$token$'lineage',$token$,'');
   EXECUTE replace(body,'cms_private.lineage','pg_temp.cms_copy_map');
 END LOOP;
 FOREACH function_signature IN ARRAY ARRAY['public.cms_delete_draft(uuid,integer)',
   'public.cms_delete_scenario(uuid,integer,uuid,uuid)','public.cms_delete_persona(uuid,integer,uuid,uuid)',
   'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)','public.cms_delete_job(uuid,integer,uuid,uuid)',
   'cms_private.content_preflight(uuid)','public.cms_publication_preflight(uuid)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(function_signature));
   body:=regexp_replace(body,'DELETE FROM cms_private\.lineage[^;]+;','','g');
   body:=replace(body,$token$'cms_private.lineage'::regclass,$token$,'');
   body:=replace(body,$token$'cms_private.lineage',$token$,'');
   body:=replace(body,$token$,'lineage_count',(SELECT count(*) FROM cms_private.lineage WHERE version_id=p_version)$token$,'');
   EXECUTE body;
 END LOOP;
 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND p.prosrc ~ 'cms_private\.lineage\M'
 ) THEN RAISE EXCEPTION 'Persistent lineage still has live database callers'; END IF;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

DROP TABLE cms_private.lineage;

-- 20261204040400_retire_draft_save_receipts.sql SHA256 fb519f5f8229fb3851d541a2095f6e18c54b76ae6ffc2a868575acd903997bf3

-- Draft mutations already serialize on the workspace and validate the
-- caller's expected revision. The browser reloads after an uncertain save.
DO $migration$
DECLARE
 fn regprocedure;
 body text;
 without_read text;
 receipt_read constant text :=
   'SELECT \* INTO receipt FROM cms_private\.receipts[^;]*;[[:space:]]*IF FOUND THEN.*?RETURN[^;]*receipt\.result[^;]*;[[:space:]]*END IF;';
BEGIN
 FOR fn IN SELECT p.oid::regprocedure FROM pg_proc p
   WHERE p.pronamespace='public'::regnamespace AND p.proname=ANY(ARRAY[
     'cms_save_scenario','cms_save_scenario_bundle','cms_save_scenario_content',
     'cms_delete_scenario','cms_save_persona_bundle','cms_delete_persona',
     'cms_save_job','cms_delete_job','cms_save_clothing_price','cms_recover_draft'])
 LOOP
   body:=pg_get_functiondef(fn);
   without_read:=regexp_replace(body,receipt_read,'');
   IF without_read=body THEN RAISE EXCEPTION 'Draft receipt lookup definition drift: %',fn; END IF;
   body:=replace(without_read,'receipt cms_private.receipts;','');
   body:=regexp_replace(body,'\m(bundle_payload|payload)[[:space:]]+jsonb[[:space:]]*:=[[:space:]]*jsonb_build_array[^;]+;','','g');
   body:=regexp_replace(body,'(INSERT INTO|UPDATE) cms_private\.receipts[^;]+;','','g');
   EXECUTE body;
 END LOOP;
 -- Popup saves use the same workspace revision lock as the other draft saves.
 fn:='public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)'::regprocedure;
 body:=pg_get_functiondef(fn);
 without_read:=regexp_replace(body,
   'select \* into prior from cms_private\.receipts[^;]*;[[:space:]]*if found then.*?return prior\.result;[[:space:]]*end if;',
   '', 'i');
 IF without_read=body THEN RAISE EXCEPTION 'Popup draft receipt lookup definition drift'; END IF;
 body:=replace(without_read,'prior cms_private.receipts;','');
 body:=regexp_replace(body,'payload jsonb := jsonb_build_array[^;]*;','','i');
 body:=regexp_replace(body,'insert into cms_private\.receipts[^;]*;','','i');
 EXECUTE body;
 fn:='public.cms_delete_draft(uuid,integer)'::regprocedure;
 body:=pg_get_functiondef(fn);
 body:=replace(body,$token$'cms_private.receipts'::regclass,$token$,'');
 body:=replace(body,$token$'cms_private.receipts',$token$,'');
 EXECUTE body;
 fn:='cms_private.copy_content_graph(uuid,uuid,jsonb)'::regprocedure;
 body:=pg_get_functiondef(fn);
 EXECUTE replace(body,$token$'receipts',$token$,'');

 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND p.prosrc ~ 'cms_private\.receipts\M'
 ) THEN RAISE EXCEPTION 'Legacy draft receipts still have live database callers'; END IF;
END $migration$;

DROP TABLE cms_private.receipts;

-- 20261204040500_remove_numerical_connection.sql SHA256 059554f3bb07b279fe83bbeec10b5874b4a360059d2226de6ddc96fa4dd697b7

-- Extend the existing staff-only operation after its draft revision lock.
DO $migration$
DECLARE
  routine regprocedure:='public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)'::regprocedure;
  body text:=pg_get_functiondef(routine);
  anchor constant text:=$anchor$ IF p_action='pause' THEN$anchor$;
BEGIN
  IF strpos(body,anchor)=0 OR body LIKE '%association_revisions%' THEN
    RAISE EXCEPTION 'Unexpected numerical connection function definition';
  END IF;
  EXECUTE replace(body,anchor,$branch$ IF p_action='remove' THEN
   DELETE FROM cms_private.numerical_associations
   WHERE version_id=p_version AND association_id=existing.association_id
     AND table_name=p_table AND row_id=p_row AND column_name=p_column;
   IF NOT FOUND THEN RAISE EXCEPTION 'No saved connection to remove.'; END IF;
   UPDATE cms_private.workspaces SET revision=revision+1 WHERE version_id=p_version;
 ELSIF p_action='pause' THEN$branch$);
END $migration$;

-- 20261204040600_general_cpi_series.sql SHA256 2fd7a9ab3b0fe387161b7191b0493afe28d056c1098e419735945f608368c51c

CREATE FUNCTION cms_private.general_cpi_options()
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT jsonb_agg(jsonb_build_object(
   'key',series.key,'label',series.label,'provider','BLS Consumer Price Index',
   'series','CUUR0000'||series.code,
   'definition',jsonb_build_object('contract','numerical-provider-v1','kind','general-cpi',
     'key',series.key,'calculation',jsonb_build_object('source','cpi','series','CUUR0000'||series.code)))
   ORDER BY series.position)
 FROM (VALUES
   (1,'general-cpi','SA0','(SA0) General Item Adjustment'),
   (2,'general-cpi-SAA','SAA','(SAA) Apparel Adjustment'),
   (3,'general-cpi-SEFV','SEFV','(SEFV) Food Away From Home Adjustment'),
   (4,'general-cpi-SAF','SAF','(SAF) Food and Beverages Adjustment'),
   (5,'general-cpi-SAF11','SAF11','(SAF11) Food at Home Adjustment'),
   (6,'general-cpi-SAE','SAE','(SAE) Education and Communication Adjustment'),
   (7,'general-cpi-SAS','SAS','(SAS) Services Adjustment'),
   (8,'general-cpi-SAM','SAM','(SAM) Medical Care Adjustment'),
   (9,'general-cpi-SEHA','SEHA','(SEHA) Rent Adjustment'),
   (10,'general-cpi-SEHF01','SEHF01','(SEHF01) Electrical Services Adjustment'),
   (11,'general-cpi-SEHF','SEHF','(SEHF) Energy Services Adjustment'),
   (12,'general-cpi-SEHG','SEHG','(SEHG) Water, Sewer, and Trash Collection Services Adjustment'),
   (13,'general-cpi-SEEB','SEEB','(SEEB) Tuition Adjustment'),
   (14,'general-cpi-SEGE','SEGE','(SEGE) Miscellaneous Personal Goods Adjustment'),
   (15,'general-cpi-SEED','SEED','(SEED) Telephone Services Adjustment'),
   (16,'general-cpi-SEEE','SEEE','(SEEE) Technology Services Adjustment')
 ) AS series(position,key,code,label)
$$;

CREATE FUNCTION cms_private.general_cpi_anchor(p_amount numeric,p_series text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT jsonb_build_object('price_cents',p_amount*100,'index',r.value,'period',r.period)
 FROM (SELECT 1) seed LEFT JOIN cms_private.latest_numerical_observations r
 ON r.query=jsonb_build_object('provider','cpi','series',p_series)
$$;

REVOKE ALL ON FUNCTION cms_private.general_cpi_options(),cms_private.general_cpi_anchor(numeric,text)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE
 patch record;
 body text;
 publisher regprocedure:='public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text:=md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;
 FOR patch IN SELECT * FROM (VALUES
 ('cms_private.staff_calculations(uuid,text,uuid,text)',
 $old$WHERE item->>'field'=p_column$old$,
 $new$WHERE item->>'field'=p_column AND (
   item#>>'{definition,calculation,source}' IS DISTINCT FROM 'cpi'
   OR EXISTS (SELECT FROM cms_private.numerical_associations a
     WHERE a.version_id=p_version AND a.table_name=p_table AND a.row_id=p_row
       AND a.column_name=p_column AND a.definition=item->'definition'))$new$),
 ('cms_private.staff_calculations(uuid,text,uuid,text)',
 $old$jsonb_build_array(jsonb_build_object('key','general-cpi','label','General CPI',
         'provider','BLS Consumer Price Index','series','CUUR0000SA0',
         'definition',cms_private.general_cpi_definition()))$old$,
 $new$cms_private.general_cpi_options()$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
 $old$definition=cms_private.general_cpi_definition()$old$,$new$definition->>'kind'='general-cpi'$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
 $old$selected<>cms_private.general_cpi_definition()$old$,$new$selected->>'kind'<>'general-cpi'$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
 $old$ IF p_definition=cms_private.general_cpi_definition() THEN$old$,
 $new$ IF p_definition#>>'{calculation,source}'='cpi' AND p_definition->>'kind'='slot'
 AND NOT EXISTS (SELECT FROM cms_private.numerical_associations a
   WHERE a.version_id=p_version AND a.association_id=p_association AND a.table_name=p_table
     AND a.row_id=p_row AND a.column_name=p_column AND a.definition=p_definition)
 THEN RAISE EXCEPTION 'This fixed-baseline CPI calculation is retired for new connections'; END IF;
 IF p_definition->>'kind'='general-cpi' THEN$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
 $old$cms_private.general_cpi_anchor((r->>p_column)::numeric)$old$,
 $new$cms_private.general_cpi_anchor((r->>p_column)::numeric,p_definition#>>'{calculation,series}')$new$),
 ('public.publish_scenario_source_edition(jsonb)',
 $old$a.definition=cms_private.general_cpi_definition()$old$,$new$a.definition->>'kind'='general-cpi'$new$),
 ('public.publish_scenario_source_edition(jsonb)',
 $old$query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb$old$,
 $new$query=jsonb_build_object('provider','cpi','series',a.definition#>>'{calculation,series}')$new$),
 ('public.cms_numerical_field_details(uuid,text,uuid,text)',
 $old$ anchor jsonb;$old$,$new$ anchor jsonb; cpi_option jsonb;$new$),
 ('public.cms_numerical_field_details(uuid,text,uuid,text)',
 $old$ IF EXISTS(SELECT FROM jsonb_array_elements(options) option WHERE option->>'key'='general-cpi') THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb;
   IF FOUND THEN
     anchor:=association.context->'cpi_anchor';
     IF association.definition IS DISTINCT FROM cms_private.general_cpi_definition()
       OR (association.status='paused' AND association.context->'paused_amount' IS DISTINCT FROM destination->p_column)
     THEN anchor:=NULL; END IF;
     cached:=cached||jsonb_build_object('general-cpi',jsonb_build_object('period',reading.period,
       'recorded_at',reading.fetched_at,'cents',CASE WHEN anchor->>'index' IS NULL
       THEN (destination->>p_column)::numeric*100
       ELSE round((anchor->>'price_cents')::numeric*reading.value/(anchor->>'index')::numeric) END));
   END IF;
 END IF;$old$,
 $new$ FOR cpi_option IN SELECT option FROM jsonb_array_elements(options) option
   WHERE option#>>'{definition,kind}'='general-cpi' LOOP
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=jsonb_build_object('provider','cpi','series',cpi_option->>'series');
   IF FOUND THEN
     anchor:=association.context->'cpi_anchor';
     IF association.definition IS DISTINCT FROM cpi_option->'definition'
       OR (association.status='paused' AND association.context->'paused_amount' IS DISTINCT FROM destination->p_column)
     THEN anchor:=NULL; END IF;
     cached:=cached||jsonb_build_object(cpi_option->>'key',jsonb_build_object('period',reading.period,
       'recorded_at',reading.fetched_at,'cents',CASE WHEN anchor->>'index' IS NULL
       THEN (destination->>p_column)::numeric*100
       ELSE round((anchor->>'price_cents')::numeric*reading.value/(anchor->>'index')::numeric) END));
   END IF;
 END LOOP;$new$)
 ) AS changes(signature,before_text,after_text)
 LOOP
   body:=pg_get_functiondef(to_regprocedure(patch.signature));
   IF body IS NULL OR length(body)-length(replace(body,patch.before_text,''))<>length(patch.before_text)
   THEN RAISE EXCEPTION 'CPI series migration definition drift: %', patch.signature; END IF;
   EXECUTE replace(body,patch.before_text,patch.after_text);
 END LOOP;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

-- 20261205000000_scenario_fact_connections.sql SHA256 e86eec6f54e74c24721cfc61a0b5041397f4d508c0d4f4d1b1679f1428c9f4fa

ALTER TABLE public.scenario_fact_copy
 ADD COLUMN fact_source jsonb,
 ADD COLUMN text_template text,
 DROP CONSTRAINT scenario_fact_copy_display_text_check,
 DROP CONSTRAINT scenario_fact_copy_source_url_check,
 ADD CHECK ((fact_source IS NULL) = (text_template IS NULL)),
 ADD CHECK ((fact_source IS NOT NULL AND display_text='') OR
   (length(btrim(display_text))>0 AND display_text !~ '[{}]')),
 ADD CHECK ((fact_source IS NOT NULL AND source_url='') OR source_url ~ '^https://');

CREATE FUNCTION cms_private.fact_tokens(p_source jsonb) RETURNS text[]
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE kind text:=p_source->>'kind'; field text; cells jsonb;
BEGIN
 CASE kind
 WHEN 'cac' THEN
   IF p_source-ARRAY['kind','id']<>'{}' OR coalesce(p_source->>'id','') !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN RAISE EXCEPTION 'Choose a CAC service fact'; END IF;
   RETURN ARRAY['value','unit','period'];
 WHEN 'cpi' THEN
   IF p_source-ARRAY['kind','series']<>'{}' OR coalesce(p_source->>'series','') !~ '^CUUR0000[A-Z0-9]{1,12}$' THEN RAISE EXCEPTION 'Enter a U.S. city average unadjusted CPI series ID'; END IF;
   RETURN ARRAY['period','prior_period','percentage','direction'];
 WHEN 'eia' THEN
   IF p_source<> '{"kind":"eia"}' THEN RAISE EXCEPTION 'Invalid electricity source'; END IF;
   RETURN ARRAY['period','dollars'];
 WHEN 'acs' THEN
   IF p_source-ARRAY['kind','table','numerator','denominator','subtract','average']<>'{}'
       OR coalesce(p_source->>'table','') !~ '^[BC][0-9]{5}[A-I]?$'
       OR jsonb_typeof(p_source->'average') IS DISTINCT FROM 'boolean'
   THEN RAISE EXCEPTION 'Enter a valid ACS table and calculation'; END IF;
   FOREACH field IN ARRAY ARRAY['numerator','denominator','subtract'] LOOP
     cells:=p_source->field;
     IF jsonb_typeof(cells) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Enter ACS cell lists'; END IF;
     IF jsonb_array_length(cells)>30 OR EXISTS (
       SELECT FROM jsonb_array_elements(cells) cell WHERE cell::text !~ '^[1-9][0-9]{0,2}$'
     ) OR (SELECT count(*)<>count(DISTINCT cell) FROM jsonb_array_elements(cells) cell)
     THEN RAISE EXCEPTION 'Use up to 30 distinct ACS cell indices per list'; END IF;
   END LOOP;
   IF (p_source->>'average')::boolean THEN
     IF jsonb_array_length(p_source->'numerator')<>1 OR p_source->'denominator'<>'[]' OR p_source->'subtract'<>'[]'
       THEN RAISE EXCEPTION 'Choose one published household-size estimate cell'; END IF;
     RETURN ARRAY['period','persons'];
   END IF;
   IF p_source->'numerator'='[]' OR p_source->'denominator'='[]' THEN RAISE EXCEPTION 'Enter numerator and denominator cells'; END IF;
   RETURN ARRAY['period','percentage'];
 ELSE RAISE EXCEPTION 'Choose a fact source';
 END CASE;
END $$;

CREATE FUNCTION cms_private.validate_fact_template(p_source jsonb,p_template text) RETURNS void
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE allowed text[]:=cms_private.fact_tokens(p_source);
BEGIN
 IF length(btrim(coalesce(p_template,''))) NOT BETWEEN 1 AND 20000
    OR regexp_replace(p_template,'\{[a-z_]+\}','','g') ~ '[{}]'
    OR NOT EXISTS(SELECT FROM regexp_matches(p_template,'\{([a-z_]+)\}','g'))
    OR EXISTS(SELECT FROM regexp_matches(p_template,'\{([a-z_]+)\}','g') token WHERE NOT token[1]=ANY(allowed))
 THEN RAISE EXCEPTION 'Enter a template using keywords supported by this fact source'; END IF;
END $$;

CREATE FUNCTION cms_private.resolve_fact_template(p_source jsonb,p_template text) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE kind text:=p_source->>'kind'; reading cms_private.latest_numerical_observations;
 service_fact jsonb; tokens jsonb; token record; result text:=p_template;
 period text; citation text; evidence jsonb; change numeric;
BEGIN
 PERFORM cms_private.validate_fact_template(p_source,p_template);
 CASE kind
 WHEN 'cac' THEN
   IF to_regclass('public.cac_service_facts') IS NULL THEN RETURN NULL; END IF;
   EXECUTE 'SELECT to_jsonb(f) FROM public.cac_service_facts f WHERE fact_id=$1'
      INTO service_fact USING (p_source->>'id')::uuid;
   IF service_fact->>'value' IS NULL THEN RETURN NULL; END IF;
   period:=service_fact->>'reporting_year';
   citation:='https://www.ourcac.org/';
   evidence:=service_fact;
   tokens:=jsonb_build_object('value',service_fact->>'value','unit',service_fact->>'unit');
 WHEN 'cpi' THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=jsonb_build_object('provider','cpi-year-pair','series',p_source->>'series');
   IF NOT FOUND THEN RETURN NULL; END IF;
   period:=reading.period;
   citation:='https://data.bls.gov/timeseries/'||(p_source->>'series');
   evidence:=reading.evidence;
   change:=round(100*((evidence#>>'{latest,value}')::numeric/(evidence#>>'{prior,value}')::numeric-1),1);
   tokens:=jsonb_build_object('prior_period',evidence#>>'{prior,period}',
      'percentage',abs(change)::text,'direction',CASE WHEN change=0 THEN 'unchanged' WHEN change<0 THEN 'lower' ELSE 'higher' END);
 WHEN 'eia' THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query='{"provider":"eia","state":"GA","sector":"RES"}';
   IF NOT FOUND THEN RETURN NULL; END IF;
   period:=reading.period;
   citation:='https://www.eia.gov/electricity/data/browser/';
   evidence:=reading.evidence;
   tokens:=jsonb_build_object('dollars',round(reading.value,2)::text);
 WHEN 'acs' THEN
   SELECT * INTO reading FROM cms_private.latest_numerical_observations
   WHERE query=p_source;
   IF NOT FOUND THEN RETURN NULL; END IF;
   period:=reading.evidence->>'period';
   citation:=reading.evidence->>'citation';
   evidence:=reading.evidence;
   tokens:=CASE WHEN (p_source->>'average')::boolean THEN jsonb_build_object('persons',round(reading.value,2)::text)
      ELSE jsonb_build_object('percentage',round(reading.value,1)::text) END;
 END CASE;
 tokens:=tokens||jsonb_build_object('period',period);
 FOR token IN SELECT * FROM jsonb_each_text(tokens) LOOP
   IF token.value IS NOT NULL THEN result:=replace(result,'{'||token.key||'}',token.value); END IF;
 END LOOP;
 IF result ~ '[{}]' OR length(btrim(result)) NOT BETWEEN 1 AND 20000 THEN RETURN NULL; END IF;
 RETURN jsonb_build_object('display_text',result,'source_url',citation,'reporting_period',period,'evidence',evidence);
END $$;

CREATE FUNCTION public.cms_preview_fact_template(p_source jsonb,p_template text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN cms_private.resolve_fact_template(p_source,p_template);
END $$;

CREATE FUNCTION public.cms_fact_service_options() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE result jsonb;
BEGIN
 PERFORM cms_private.require_staff();
 IF to_regclass('public.cac_service_facts') IS NULL THEN RETURN '[]'; END IF;
 EXECUTE 'SELECT coalesce(jsonb_agg(jsonb_build_object(''id'',fact_id,''title'',fact_title,''year'',reporting_year) ORDER BY fact_title,reporting_year DESC,fact_id),''[]'') FROM public.cac_service_facts WHERE value IS NOT NULL' INTO result;
 RETURN result;
END $$;

CREATE FUNCTION public.record_acs_fact_reading(p_source jsonb,p_year integer,p_value numeric,p_evidence jsonb) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE average boolean;
BEGIN
 PERFORM cms_private.require_maintenance();
 PERFORM cms_private.fact_tokens(p_source);
 average:=(p_source->>'average')::boolean;
 IF p_source->>'kind' IS DISTINCT FROM 'acs' OR p_year IS NULL OR p_year NOT BETWEEN 2020 AND extract(year FROM now())::integer
   OR p_value IS NULL OR NOT (CASE WHEN average THEN p_value>0 AND p_value<=20 ELSE p_value BETWEEN 0 AND 100 END)
   OR jsonb_typeof(p_evidence) IS DISTINCT FROM 'object'
 THEN RAISE EXCEPTION 'Invalid ACS fact observation'; END IF;
 PERFORM cms_private.cache_numerical_reading(p_source,p_year::text,clock_timestamp(),p_value,
   CASE WHEN average THEN 'persons' ELSE 'percent' END,
   p_evidence||jsonb_build_object('period',(p_year-4)::text||'–'||p_year::text,
     'citation','https://api.census.gov/data/'||p_year||'/acs/acs5','geography','Sandy Springs, Georgia'));
END $$;

CREATE FUNCTION cms_private.apply_fact_templates(p_version uuid,p_allow_carry_forward boolean) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE fact record; resolved jsonb;
BEGIN
 FOR fact IN SELECT * FROM public.scenario_fact_copy WHERE version_id=p_version AND fact_source IS NOT NULL LOOP
   resolved:=cms_private.resolve_fact_template(fact.fact_source,fact.text_template);
   IF resolved IS NULL THEN
     IF NOT p_allow_carry_forward THEN
       RAISE EXCEPTION 'No usable observation for the % fact in scenario %. Preview its template before publishing.',fact.fact_role,fact.scenario_id;
     END IF;
     CONTINUE;
   END IF;
   UPDATE public.scenario_fact_copy SET display_text=resolved->>'display_text',
     source_url=resolved->>'source_url',reporting_period=resolved->>'reporting_period',evidence=resolved->'evidence'
   WHERE version_id=p_version AND scenario_id=fact.scenario_id AND fact_role=fact.fact_role;
 END LOOP;
END $$;

REVOKE ALL ON FUNCTION cms_private.fact_tokens(jsonb),cms_private.validate_fact_template(jsonb,text),
 cms_private.resolve_fact_template(jsonb,text),cms_private.apply_fact_templates(uuid,boolean),
 public.cms_preview_fact_template(jsonb,text),public.cms_fact_service_options(),
 public.record_acs_fact_reading(jsonb,integer,numeric,jsonb)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_preview_fact_template(jsonb,text),public.cms_fact_service_options() TO authenticated;
GRANT EXECUTE ON FUNCTION public.record_acs_fact_reading(jsonb,integer,numeric,jsonb) TO service_role;

DO $migration$
DECLARE patch record; body text;
BEGIN
 FOR patch IN SELECT * FROM (VALUES
 ('public.numerical_refresh_state()',
  $old$'source_version',v,$old$,
  $new$'source_version',v,'fact_sources',(SELECT coalesce(jsonb_agg(DISTINCT fact_source),'[]')
     FROM public.scenario_fact_copy WHERE version_id=v AND fact_source IS NOT NULL),$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$roles text[]$old$,$new$source jsonb; template text; roles text[]$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$'reporting_period','copy_kind','verified')$old$,
  $new$'reporting_period','copy_kind','verified','fact_source','text_template')$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$ IF length(btrim(coalesce(f->>'display_text',''))) NOT BETWEEN 1 AND 20000 OR (f->>'display_text') ~ '[{}]' OR coalesce(f->>'source_url','') !~ '^https://[^[:space:]]+$' OR coalesce(f->>'copy_kind','') NOT IN ('fact','context') THEN RAISE EXCEPTION 'Invalid scenario fact content'; END IF;$old$,
  $new$ source:=nullif(f->'fact_source','null');
 template:=f->>'text_template';
 IF (source IS NULL) <> (template IS NULL) THEN RAISE EXCEPTION 'A fact source and template must be saved together'; END IF;
 IF source IS NOT NULL THEN PERFORM cms_private.validate_fact_template(source,template); END IF;
 IF original IS NOT NULL AND NOT(f ? 'fact_source') AND EXISTS (SELECT FROM public.scenario_fact_copy
   WHERE version_id=p_version AND scenario_id=p_scenario AND fact_role=original AND fact_source IS NOT NULL)
 THEN RAISE EXCEPTION 'Reload the editor before editing this connected fact'; END IF;
 IF source IS NOT NULL AND coalesce(f->>'copy_kind','') NOT IN ('fact','context') THEN RAISE EXCEPTION 'Invalid scenario fact type'; END IF;
 IF source IS NULL AND (length(btrim(coalesce(f->>'display_text',''))) NOT BETWEEN 1 AND 20000 OR (f->>'display_text') ~ '[{}]' OR coalesce(f->>'source_url','') !~ '^https://[^[:space:]]+$' OR coalesce(f->>'copy_kind','') NOT IN ('fact','context')) THEN RAISE EXCEPTION 'Invalid scenario fact content'; END IF;$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$ role:=f->>'fact_role'; original:=f->>'original_role';
 IF original IS NULL THEN
 INSERT$old$,
  $new$ role:=f->>'fact_role'; original:=f->>'original_role';
 source:=nullif(f->'fact_source','null'); template:=f->>'text_template';
 IF original IS NULL THEN
 INSERT$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$reporting_period,copy_kind,verified)
 VALUES(sid,p_version,role,'cms:'||gen_random_uuid()::text,f->>'display_text',f->>'source_url',f->>'reporting_period',f->>'copy_kind',coalesce((f->>'verified')::boolean,false));$old$,
  $new$reporting_period,copy_kind,verified,fact_source,text_template)
 VALUES(sid,p_version,role,'cms:'||gen_random_uuid()::text,
   CASE WHEN source IS NULL THEN f->>'display_text' ELSE '' END,
   CASE WHEN source IS NULL THEN f->>'source_url' ELSE '' END,
   CASE WHEN source IS NULL THEN f->>'reporting_period' END,
   f->>'copy_kind',coalesce((f->>'verified')::boolean,false),source,template);$new$),
 ('public.cms_save_scenario_content(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb)',
  $old$SET display_text=f->>'display_text',source_url=f->>'source_url',reporting_period=CASE WHEN f ? 'reporting_period'$old$,
  $new$SET fact_source=source,text_template=template,
  display_text=CASE WHEN source IS NULL THEN f->>'display_text' ELSE display_text END,
  source_url=CASE WHEN source IS NULL THEN f->>'source_url' ELSE source_url END,
  reporting_period=CASE WHEN source IS NULL AND f ? 'reporting_period'$new$),
 ('cms_private.content_preflight(uuid)',
  $old$IF nullif(btrim(x.display_text),'') IS NULL OR x.display_text ~ '[{}]' OR x.source_url !~ '^https://' OR nullif(btrim(x.semantic_key),'') IS NULL THEN$old$,
  $new$IF nullif(btrim(x.semantic_key),'') IS NULL OR (x.fact_source IS NOT NULL AND NOT w.maintenance
   AND cms_private.resolve_fact_template(x.fact_source,x.text_template) IS NULL) OR (
   (nullif(btrim(x.display_text),'') IS NULL OR x.display_text ~ '[{}]' OR x.source_url !~ '^https://')
   AND (x.fact_source IS NULL OR cms_private.resolve_fact_template(x.fact_source,x.text_template) IS NULL)
  ) THEN$new$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $old$ report:=cms_private.content_preflight(p_version);$old$,
  $new$ PERFORM cms_private.apply_fact_templates(p_version,w.maintenance);
 report:=cms_private.content_preflight(p_version);$new$),
 ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
  $old$ expected:=expected||jsonb_build_array(item-generated);$old$,
  $new$ IF t='scenario_fact_copy' AND jsonb_typeof(item->'fact_source')='object'
   AND EXISTS(SELECT FROM public.content_versions WHERE version_id=p_target AND status='published') THEN
   item:=item||coalesce(cms_private.resolve_fact_template(item->'fact_source',item->>'text_template'),'{}');
 END IF;
 expected:=expected||jsonb_build_array(item-generated);$new$)
 ) AS patches(signature,before_text,after_text)
 LOOP
   body:=pg_get_functiondef(to_regprocedure(patch.signature));
   IF body IS NULL OR length(body)-length(replace(body,patch.before_text,''))<>length(patch.before_text)
     THEN RAISE EXCEPTION 'Fact connection migration definition drift: %',patch.signature; END IF;
   EXECUTE replace(body,patch.before_text,patch.after_text);
 END LOOP;
END $migration$;

-- 20261205000100_acs_fact_geography.sql SHA256 91908b6e5e17246245a7691cf6712c5658e985b5661f45ce9e6791934e085d2b

-- Legacy connections and their existing cache entries implicitly use Sandy Springs.
CREATE FUNCTION cms_private.acs_fact_query(p_source jsonb)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT CASE WHEN p_source->'geography'='{"state":"13","place":"68516"}'::jsonb
   THEN p_source-'geography' ELSE p_source END
$$;
REVOKE ALL ON FUNCTION cms_private.acs_fact_query(jsonb)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE patch record; body text;
BEGIN
 FOR patch IN SELECT * FROM (VALUES
 ('cms_private.fact_tokens(jsonb)',
 $old$'denominator','subtract','average']$old$,
 $new$'denominator','subtract','average','geography']$new$),
 ('cms_private.fact_tokens(jsonb)',
 $old$   FOREACH field IN ARRAY ARRAY['numerator','denominator','subtract'] LOOP$old$,
 $new$   IF p_source ? 'geography' AND (
     jsonb_typeof(p_source->'geography') IS DISTINCT FROM 'object'
     OR (p_source->'geography')-ARRAY['state','place']<>'{}'
     OR jsonb_typeof(p_source#>'{geography,state}') IS DISTINCT FROM 'string'
     OR jsonb_typeof(p_source#>'{geography,place}') IS DISTINCT FROM 'string'
     OR p_source#>>'{geography,state}' !~ '^[0-9]{2}$'
     OR p_source#>>'{geography,place}' !~ '^[0-9]{5}$'
   ) THEN RAISE EXCEPTION 'Choose a Census state and place'; END IF;
   FOREACH field IN ARRAY ARRAY['numerator','denominator','subtract'] LOOP$new$),
 ('cms_private.resolve_fact_template(jsonb,text)',
 $old$   WHERE query=p_source;$old$,
 $new$   WHERE query=cms_private.acs_fact_query(p_source);$new$),
 ('public.record_acs_fact_reading(jsonb,integer,numeric,jsonb)',
 $old$ PERFORM cms_private.cache_numerical_reading(p_source,$old$,
 $new$ IF p_source ? 'geography' OR p_evidence ? 'state' OR p_evidence ? 'place' THEN
   IF p_evidence->>'state' IS DISTINCT FROM coalesce(p_source#>>'{geography,state}','13')
     OR p_evidence->>'place' IS DISTINCT FROM coalesce(p_source#>>'{geography,place}','68516')
     OR nullif(btrim(p_evidence->>'geography'),'') IS NULL
   THEN RAISE EXCEPTION 'ACS reading geography does not match its connection'; END IF;
 END IF;
 PERFORM cms_private.cache_numerical_reading(cms_private.acs_fact_query(p_source),$new$),
 ('public.record_acs_fact_reading(jsonb,integer,numeric,jsonb)',
 $old$'geography','Sandy Springs, Georgia'$old$,
 $new$'geography',coalesce(p_evidence->>'geography','Sandy Springs, Georgia')$new$)
 ) AS patches(signature,before_text,after_text)
 LOOP
   body:=pg_get_functiondef(to_regprocedure(patch.signature));
   IF body IS NULL OR length(body)-length(replace(body,patch.before_text,''))<>length(patch.before_text)
     THEN RAISE EXCEPTION 'ACS geography migration definition drift: %',patch.signature; END IF;
   EXECUTE replace(body,patch.before_text,patch.after_text);
 END LOOP;
END $migration$;

DO $upgrade_postflight$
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
