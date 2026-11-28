BEGIN;

-- Project the evidence tied to an accepted operation. Keep the provider payload
-- private and never derive a historical wage input from the calculated wage.
CREATE FUNCTION cms_private.numerical_display_evidence(
 definition jsonb, provenance jsonb, raw jsonb, simulated boolean, accepted_at timestamptz
) RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE kind text:=definition->>'kind'; period text; series text; link text; baseline_period text;
 input jsonb; baseline_index jsonb; details jsonb; provider text; units text;
BEGIN
 IF provenance IS NULL THEN RETURN NULL; END IF;
 period:=coalesce(provenance->>'period',provenance#>>'{freshness,observationPeriod}');
 IF kind='wage' THEN
   provider:='Bureau of Labor Statistics';
   IF NOT simulated AND provenance->>'provider'='bls-oews' THEN
     IF provenance->>'source_url' ~ '^https://data\.bls\.gov/timeseries/OEUM[0-9]+$' THEN
       link:=provenance->>'source_url';
     END IF;
     IF jsonb_typeof(provenance#>'{source_observation,amount}')='number'
       AND provenance#>>'{source_observation,unit}' IN ('hourly','annual')
       AND link='https://data.bls.gov/timeseries/'|| (provenance#>>'{source_observation,series}') THEN
       series:=provenance#>>'{source_observation,series}';
       input:=provenance#>'{source_observation,amount}';
       units:=provenance#>>'{source_observation,unit}';
     END IF;
   END IF;
   details:=jsonb_build_object('soc',definition->>'soc','area',definition->>'area');
 ELSIF kind='rent' THEN
   provider:='RentCast';
   input:=provenance#>ARRAY['observation','bedroomAverages',definition#>>'{calculation,household,bedrooms}','averageRent'];
   units:='market_rent';
   details:=jsonb_build_object(
     'bedrooms',definition#>'{calculation,household,bedrooms}',
     'share',definition#>'{calculation,household,share}',
     'listings',provenance#>ARRAY['observation','bedroomAverages',definition#>>'{calculation,household,bedrooms}','totalListings'],
     'zip_count',CASE WHEN jsonb_typeof(provenance#>'{observation,zipCodes}')='array'
       THEN jsonb_array_length(provenance#>'{observation,zipCodes}') END);
 ELSIF definition#>>'{calculation,source}'='eia' THEN
   provider:='U.S. Energy Information Administration';
   input:=provenance#>'{electricity,amount}';
   units:='electricity_bill';
 ELSIF definition#>>'{calculation,source}'='cpi' THEN
   provider:='Bureau of Labor Statistics';
   units:='index';
   baseline_period:=definition#>>'{calculation,baselinePeriod}';
   series:=coalesce(provenance#>>'{freshness,observationSeries}',
     CASE WHEN EXISTS (
       SELECT 1 FROM jsonb_array_elements(coalesce(raw->'warnings','[]')) w
       WHERE w->>'source'=definition->>'key' AND w->>'message' LIKE 'Used general all-items CPI because the category observation was unavailable%'
     ) THEN 'CUUR0000SA0' ELSE definition#>>'{calculation,series}' END);
   IF series ~ '^CUUR[0-9A-Z]+$' THEN
     SELECT point->'value' INTO input
       FROM jsonb_array_elements(coalesce(provenance#>ARRAY['observations',series],'[]')) point
       WHERE point->>'period'=period LIMIT 1;
     SELECT point->'value' INTO baseline_index
       FROM jsonb_array_elements(coalesce(provenance#>ARRAY['observations',series],'[]')) point
       WHERE point->>'period'=baseline_period LIMIT 1;
     IF input IS NOT NULL AND baseline_index IS NOT NULL AND NOT simulated THEN
       link:='https://data.bls.gov/timeseries/'||series;
     END IF;
   END IF;
 ELSE
   RETURN NULL;
 END IF;
 RETURN jsonb_build_object('provider',provider,'period',period,'accepted_at',accepted_at,'simulated',simulated,
   'input',CASE WHEN jsonb_typeof(input)='number' THEN input END,'unit',units,'series',series,'citation',link,
   'baseline_index',baseline_index,'baseline_period',baseline_period) || coalesce(details,'{}');
END $$;
REVOKE ALL ON FUNCTION cms_private.numerical_display_evidence(jsonb,jsonb,jsonb,boolean,timestamptz)
 FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION public.cms_numerical_field_details(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE review jsonb; existing cms_private.numerical_associations; job jsonb;
 job_context jsonb; source_evidence jsonb; applied_evidence jsonb; applied_version uuid;
BEGIN
 PERFORM cms_private.require_staff();
 review:=public.cms_numerical_field_review(p_version,p_table,p_row,p_column);
 SELECT * INTO existing FROM cms_private.numerical_associations
   WHERE version_id=p_version AND table_name=p_table AND row_id=p_row AND column_name=p_column;
 IF p_table='jobs' AND (review->>'exists')::boolean THEN
   job:=cms_private.content_row(p_version,p_table,p_row);
   job_context:=jsonb_build_object(
     'title',job->>'title','soc',job->>'soc_code','area',job->>'area_code','area_name',job->>'area_name',
     'geography',job->>'geography_level','hours',job->'hours_per_week','weekly_gross',job->'weekly_gross_income',
     'previous',CASE WHEN existing.association_id IS NOT NULL THEN jsonb_build_object(
       'soc',existing.definition->>'soc','area',existing.definition->>'area',
       'area_name',existing.context->>'area_name','geography',existing.context->>'geography_level') END);
 END IF;
 IF jsonb_typeof(review->'observation')='object' AND existing.association_id IS NOT NULL THEN
   WITH RECURSIVE ancestors(version_id) AS (
     SELECT p_version UNION SELECT w.source_version FROM ancestors a JOIN cms_private.workspaces w USING(version_id)
   )
   SELECT cms_private.numerical_display_evidence(existing.definition,o.provenance,raw.observation,
       coalesce(op.result->>'status'='fixture',false) OR o.provenance ? 'fixture',op.committed_at)
   INTO source_evidence
   FROM ancestors a
   JOIN cms_private.numerical_operations op ON op.source_version=a.version_id
   JOIN LATERAL jsonb_array_elements(op.payload->'observations') projected ON true
   JOIN cms_private.numerical_observations o ON o.observation_id=(projected->>'observation_id')::uuid
   LEFT JOIN cms_private.provider_observations raw ON raw.request_id=op.operation_id
   WHERE op.committed_at=(review#>>'{observation,recorded_at}')::timestamptz
     AND o.source_id=existing.source_id AND o.provenance->'association_definition'=existing.definition
   LIMIT 1;
 END IF;
 applied_version:=(review#>>'{history,0,version_id}')::uuid;
 IF p_table='jobs' AND applied_version IS NOT NULL AND existing.association_id IS NOT NULL THEN
   SELECT cms_private.numerical_display_evidence(o.provenance->'association_definition',o.provenance,raw.observation,
       coalesce(op.result->>'status'='fixture',false) OR o.provenance ? 'fixture',op.committed_at)
   INTO applied_evidence
   FROM cms_private.numerical_effects e
   JOIN cms_private.numerical_observations o USING(observation_id)
   LEFT JOIN cms_private.numerical_operations op ON op.result_version=e.version_id AND EXISTS (
     SELECT 1 FROM jsonb_array_elements(op.payload->'observations') projected
       WHERE projected->>'observation_id'=e.observation_id::text)
   LEFT JOIN cms_private.provider_observations raw ON raw.request_id=op.operation_id
   WHERE e.version_id=applied_version AND e.association_id=existing.association_id LIMIT 1;
 END IF;
 RETURN review || jsonb_build_object('wage_context',job_context,'source_evidence',source_evidence,
   'last_applied_evidence',applied_evidence);
END $$;
REVOKE ALL ON FUNCTION public.cms_numerical_field_details(uuid,text,uuid,text)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_numerical_field_details(uuid,text,uuid,text) TO authenticated;

NOTIFY pgrst,'reload schema';
COMMIT;
