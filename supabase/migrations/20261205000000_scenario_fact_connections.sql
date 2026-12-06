BEGIN;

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

NOTIFY pgrst,'reload schema';
COMMIT;
