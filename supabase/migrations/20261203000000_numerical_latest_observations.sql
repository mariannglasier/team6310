BEGIN;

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
COMMIT;
