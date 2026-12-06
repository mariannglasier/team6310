BEGIN;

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

NOTIFY pgrst,'reload schema';
COMMIT;
