BEGIN;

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

NOTIFY pgrst,'reload schema';
COMMIT;
