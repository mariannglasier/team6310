BEGIN;

CREATE OR REPLACE FUNCTION cms_private.numerical_display_evidence(
 definition jsonb, provenance jsonb, raw jsonb, simulated boolean, accepted_at timestamptz
) RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE kind text:=definition->>'kind'; period text; series text; link text; baseline_period text;
 input jsonb; baseline_index jsonb; details jsonb; provider text; units text;
 archive_url text; archive_release text;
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
   -- The source can be genuine even when the local application is simulated.
   IF simulated AND provenance->>'fixture'='archived BLS source, simulated local application'
     AND provenance->>'provider'='bls-oews'
     AND provenance#>>'{source_observation,unit}'='hourly'
     AND jsonb_typeof(provenance#>'{source_observation,amount}')='number'
     AND provenance#>>'{source_observation,series}' =
       'OEUM'||lpad(definition->>'area',7,'0')||'000000'||replace(definition->>'soc','-','')||'08'
     AND provenance#>>'{source_observation,archive_period}' = 'May '||period
     AND period ~ '^[0-9]{4}$' AND definition->>'area' ~ '^[0-9]{5}$'
     AND provenance#>>'{source_observation,archive_url}' =
       'https://www.bls.gov/oes/'||period||'/may/oes_'||(definition->>'area')||'.htm'
   THEN
     archive_url:=provenance#>>'{source_observation,archive_url}';
     archive_release:=provenance#>>'{source_observation,archive_period}';
     series:=provenance#>>'{source_observation,series}';
     input:=provenance#>'{source_observation,amount}';
     units:='hourly';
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
   'baseline_index',baseline_index,'baseline_period',baseline_period)
   || CASE WHEN archive_url IS NOT NULL THEN jsonb_build_object(
     'archive_url',archive_url,'archive_release',archive_release) ELSE '{}'::jsonb END
   || coalesce(details,'{}');
END $$;
REVOKE ALL ON FUNCTION cms_private.numerical_display_evidence(jsonb,jsonb,jsonb,boolean,timestamptz)
 FROM PUBLIC,anon,authenticated,service_role;

NOTIFY pgrst,'reload schema';
COMMIT;
