BEGIN;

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

NOTIFY pgrst,'reload schema';
COMMIT;
