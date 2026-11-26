-- REVIEW CANDIDATE ONLY. Never executed. Requires the prepared CMS schema.
-- Folded into the single-file CMS installer AFTER its retained release gate.
-- This file is not a workaround for that gate or deployment authorization.
-- Existing signature/owner/ACL remain; only the publisher body is replaced.
-- Binding-override policy and isolated execution evidence require review.
BEGIN;
SET LOCAL search_path = pg_catalog,public;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SELECT pg_advisory_xact_lock(6310,1115);

DO $source_compatibility_preconditions$
BEGIN
 IF current_user<>'postgres' OR current_setting('server_version_num')::integer<>170011 THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-TARGET: reviewed postgres/17.11 target required'; END IF;
 IF to_regnamespace('source_refresh_private') IS NOT NULL THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PARTIAL: existing compatibility state requires reconciliation'; END IF;
 IF to_regclass('cms_private.lineage') IS NULL OR to_regclass('cms_private.workspaces') IS NULL
  OR to_regprocedure('cms_private.publication_heads()') IS NULL THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-CMS: install final CMS definitions in the same transaction first'; END IF;
 IF md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure))
   IS DISTINCT FROM '50aca7c8a1fc0f11ef05891c200d0373'
  OR (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)<>'postgres'
  OR (SELECT proacl::text FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)
   IS DISTINCT FROM '{postgres=X/postgres,service_role=X/postgres}' THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PUBLISHER: captured hosted D019 publisher/ACL changed; compare, never overwrite blindly'; END IF;
END $source_compatibility_preconditions$;

CREATE SCHEMA source_refresh_private AUTHORIZATION postgres;
REVOKE ALL ON SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;

CREATE TABLE source_refresh_private.receipts (
 request_hash text PRIMARY KEY,
 source_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 result_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 changed boolean NOT NULL,
 operation text NOT NULL,
 catalog jsonb NOT NULL,
 report jsonb NOT NULL,
 committed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE UNIQUE INDEX source_refresh_one_parent ON source_refresh_private.receipts(result_version) WHERE changed;
CREATE TABLE source_refresh_private.lineage (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 table_name text NOT NULL,
 source_id uuid NOT NULL,
 draft_id uuid NOT NULL,
 PRIMARY KEY(version_id,table_name,source_id),
 UNIQUE(version_id,table_name,draft_id)
);
CREATE TABLE source_refresh_private.bindings (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 binding_id uuid NOT NULL,
 table_name text NOT NULL CHECK(table_name IN('jobs','personas','choices','persona_expenses','scenario_fact_copy','scenario_edition_prices')),
 row_id uuid NOT NULL,
 locator jsonb NOT NULL,
 expected jsonb NOT NULL,
 guard jsonb NOT NULL,
 PRIMARY KEY(version_id,binding_id)
);
CREATE TABLE source_refresh_private.observations (
 binding_id uuid PRIMARY KEY,
 clock jsonb NOT NULL,
 value jsonb NOT NULL,
 overridden boolean NOT NULL DEFAULT false
);
ALTER TABLE source_refresh_private.receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE source_refresh_private.lineage ENABLE ROW LEVEL SECURITY;
ALTER TABLE source_refresh_private.bindings ENABLE ROW LEVEL SECURITY;
ALTER TABLE source_refresh_private.observations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ALL TABLES IN SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;

-- A binding maps exactly one existing source-controlled slot. It never matches
-- authored rows by title/name during later refreshes. Unknown rows remain authored.
CREATE FUNCTION source_refresh_private.capture(p_row jsonb,p_locator jsonb) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE v jsonb; g jsonb:='{}'; k text:=p_locator->>'kind';
BEGIN
 CASE k
 WHEN 'choice' THEN
  v:=jsonb_build_object('balance_change',p_row->'balance_change','upfront_cost',p_row->'upfront_cost');
  g:=jsonb_build_object('choice_text',p_row->'choice_text','requires_cac',p_row->'requires_cac','has_destination',p_row->>'next_scenario_id' IS NOT NULL);
 WHEN 'tax_choice' THEN
  v:=jsonb_build_object('balance_change',p_row->'balance_change','upfront_cost',p_row->'upfront_cost','response_text',p_row->'response_text');
  g:=jsonb_build_object('choice_text',p_row->'choice_text','requires_cac',p_row->'requires_cac','has_destination',p_row->>'next_scenario_id' IS NOT NULL);
 WHEN 'expense_amount' THEN v:=jsonb_build_object('amount',p_row->'amount'); g:=jsonb_build_object('name',p_row->'name');
 WHEN 'expense_fee' THEN v:=jsonb_build_object('late_fee_amount',p_row->'late_fee_amount'); g:=jsonb_build_object('name',p_row->'name');
 WHEN 'fact' THEN v:=jsonb_build_object('display_text',p_row->'display_text','copy_kind',p_row->'copy_kind','source_url',p_row->'source_url'); g:=jsonb_build_object('semantic_key',p_row->'semantic_key');
 WHEN 'wage' THEN v:=jsonb_build_object('median_hourly_wage',p_row->'median_hourly_wage','wage_year',p_row->'wage_year','wage_source_url',p_row->'wage_source_url'); g:=jsonb_build_object('soc_code',p_row->'soc_code','area_code',p_row->'area_code');
 WHEN 'starting_balance' THEN v:=jsonb_build_object('general_starting_balance',p_row->'general_starting_balance');
 WHEN 'clothing' THEN v:=jsonb_build_object('clothing_cost',p_row->'clothing_cost');
 ELSE RAISE EXCEPTION 'SOURCE-COMPAT-BINDING: unknown slot %',k;
 END CASE;
 RETURN jsonb_build_object('value',v,'guard',g);
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.capture(jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

-- Project ONLY existing financial/numerical-fact bindings. No scenario/title,
-- scheduling, eligibility, fact role, evidence, or relationship writes are exposed.
CREATE FUNCTION source_refresh_private.project(p_catalog jsonb,p_locator jsonb) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE k text:=p_locator->>'kind'; card jsonb; ch jsonb; fact jsonb; wage jsonb;
 v jsonb; keys text[]; key text; clocks jsonb:='{}'; stamp text; amount numeric; fee numeric; refund numeric;
BEGIN
 IF p_locator->>'card'='D019' THEN RAISE EXCEPTION 'SOURCE-COMPAT-D019: retired identifier cannot be bound'; END IF;
 SELECT value INTO card FROM jsonb_array_elements(p_catalog->'cards') WHERE value->>'key'=p_locator->>'card';
 CASE k
 WHEN 'clothing' THEN v:=jsonb_build_object('clothing_cost',(p_catalog->>'clothing')::numeric); keys:=ARRAY['clothing'];
 WHEN 'starting_balance' THEN
  IF NOT (p_catalog->'startingBalances' ? (p_locator->>'household')) THEN RETURN NULL; END IF;
  v:=jsonb_build_object('general_starting_balance',(p_catalog->'startingBalances'->>(p_locator->>'household'))::numeric); keys:=ARRAY['starting-balance'];
 WHEN 'wage' THEN
  SELECT value INTO wage FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) WHERE value->>'socCode'=p_locator->>'soc';
  IF wage IS NULL THEN RETURN NULL; END IF;
  IF wage->>'sourceUrl' IS DISTINCT FROM 'https://data.bls.gov/timeseries/OEUM'||lpad(p_locator->>'area',7,'0')||'000000'||replace(p_locator->>'soc','-','')||'08'
   AND NOT coalesce((p_catalog->'freshness'->('wage:'||(p_locator->>'soc'))->>'status'='carried_forward'
    AND wage->>'sourceUrl'=p_locator->>'declared_source_url'),false) THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-WAGE-IDENTITY: provider SOC/area series does not match binding'; END IF;
  v:=jsonb_build_object('median_hourly_wage',(wage->>'hourly')::numeric,'wage_year',(wage->>'year')::integer,'wage_source_url',wage->>'sourceUrl'); keys:=ARRAY['wage:'||(p_locator->>'soc')];
 WHEN 'choice','tax_choice' THEN
  SELECT value INTO ch FROM jsonb_array_elements(card->'choices') WHERE value->>'key'=p_locator->>'choice';
  IF ch IS NULL THEN RETURN NULL; END IF;
  IF k='tax_choice' THEN
   refund:=coalesce((p_catalog->'refunds'->>(p_locator->>'household'))::numeric,(p_catalog->>'taxRefund')::numeric);
   fee:=CASE WHEN ch->>'key'='PAID' THEN (p_catalog->>'taxFee')::numeric ELSE 0 END;
   v:=jsonb_build_object('balance_change',refund-fee,'upfront_cost',fee,'response_text',
    'Your tax credit was $'||to_char(refund,'FM999999990.00')||'. Preparation fee: $'||to_char(fee,'FM999999990.00')||'.');
   keys:=ARRAY['tax:'||(p_locator->>'household'),'tax-fee'];
  ELSE
   v:=jsonb_build_object('balance_change',(ch->>'amount')::numeric,'upfront_cost',(ch->>'upfront_cost')::numeric); keys:=ARRAY[p_locator->>'choice'];
  END IF;
 WHEN 'expense_amount' THEN
  amount:=CASE WHEN p_locator->>'card'='D006' THEN coalesce((p_catalog->'rents'->>(p_locator->>'household'))::numeric,(p_catalog->'provisionalRents'->>(p_locator->>'household'))::numeric) ELSE (card->'bill'->>'amount')::numeric END;
  IF amount IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('amount',amount); keys:=ARRAY[(p_locator->>'card')||':bill'];
 WHEN 'expense_fee' THEN
  IF card->'bill'->>'fee' IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('late_fee_amount',(card->'bill'->>'fee')::numeric); keys:=ARRAY[(p_locator->>'card')||':fee'];
 WHEN 'fact' THEN
  SELECT value INTO fact FROM jsonb_array_elements(card->'facts') WHERE value->>'role'='general' AND value->>'semantic_key'=p_locator->>'semantic_key';
  IF fact IS NULL THEN RETURN NULL; END IF;
  v:=jsonb_build_object('display_text',fact->>'text','copy_kind',fact->>'copy_kind','source_url',fact->>'source_url'); keys:=ARRAY['fact:'||(p_locator->>'card')];
 ELSE RAISE EXCEPTION 'SOURCE-COMPAT-BINDING: unknown incoming slot';
 END CASE;
 IF EXISTS(SELECT 1 FROM jsonb_each(v) x WHERE x.value='null'::jsonb) THEN RAISE EXCEPTION 'SOURCE-COMPAT-VALUE: incomplete bound value'; END IF;
 FOR key IN SELECT unnest(keys) LOOP
  stamp:=CASE WHEN k='fact' AND p_catalog->'_source_request'->>'operation'='source-fact-repair'
   THEN p_catalog->'_source_request'->>'checked_at'
   ELSE coalesce(p_catalog->'freshness'->key->>'lastSuccessfulAt',p_catalog->'freshness'->key->>'checkedAt',p_catalog->>'checkedAt') END;
  -- Missing clocks fail closed for changed slots; never substitute server now().
  clocks:=clocks||jsonb_build_object(key,stamp);
 END LOOP;
 IF k='wage' AND ((v->>'median_hourly_wage')::numeric NOT BETWEEN 5 AND 200 OR v->>'wage_source_url' !~ '^https://') THEN RAISE EXCEPTION 'SOURCE-COMPAT-WAGE: invalid provider value'; END IF;
 IF k IN('choice','tax_choice','expense_amount','expense_fee','starting_balance','clothing','wage') AND EXISTS(
  SELECT 1 FROM jsonb_each(v) x WHERE x.key NOT IN('response_text','wage_source_url') AND jsonb_typeof(x.value)<>'number') THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-NUMBER: non-finite or non-numeric provider value'; END IF;
 IF k IN('choice','tax_choice','expense_amount','expense_fee','starting_balance','clothing') AND EXISTS(
  SELECT 1 FROM jsonb_each(v) x WHERE jsonb_typeof(x.value)='number' AND
   (abs((x.value#>>'{}')::numeric)>=10000000000 OR (x.value#>>'{}')::numeric<>round((x.value#>>'{}')::numeric,2))) THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-MONEY: finite exact cents required'; END IF;
 IF k IN('expense_amount','expense_fee','starting_balance','clothing') AND EXISTS(SELECT 1 FROM jsonb_each(v) x WHERE (x.value#>>'{}')::numeric<0) THEN RAISE EXCEPTION 'SOURCE-COMPAT-MONEY: negative amount'; END IF;
 IF k='fact' AND (v->>'display_text' ~ '[{}]' OR nullif(btrim(v->>'display_text'),'') IS NULL OR v->>'copy_kind' NOT IN('fact','context') OR v->>'source_url' !~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'SOURCE-COMPAT-FACT: invalid bound rendering'; END IF;
 RETURN jsonb_build_object('value',v,'clock',clocks);
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.project(jsonb,jsonb) FROM PUBLIC,anon,authenticated,service_role;

-- Parent/ID traversal covers CMS copies and automatic copies, without assigning
-- a staff identity or manufacturing a CMS permit for maintenance.
CREATE FUNCTION source_refresh_private.ancestors(p_version uuid,p_family text,p_id uuid)
RETURNS TABLE(version_id uuid,row_id uuid,depth integer)
LANGUAGE sql STABLE SET search_path='' AS $$
 WITH RECURSIVE walk(v,id,d,path) AS (
  SELECT p_version,p_id,0,ARRAY[p_version]
  UNION ALL
  SELECT parent.v,CASE WHEN p_family='scenario_edition_prices' THEN parent.v ELSE link.source_id END,w.d+1,w.path||parent.v
  FROM walk w
  JOIN LATERAL (
   SELECT source_version AS v FROM cms_private.workspaces WHERE version_id=w.v
   UNION ALL SELECT source_version FROM source_refresh_private.receipts WHERE result_version=w.v AND changed
  ) parent ON NOT parent.v=ANY(w.path)
  LEFT JOIN LATERAL (
   SELECT source_id FROM cms_private.lineage WHERE version_id=w.v AND table_name=p_family AND draft_id=w.id
   UNION ALL SELECT source_id FROM source_refresh_private.lineage WHERE version_id=w.v AND table_name=p_family AND draft_id=w.id
  ) link ON true
  WHERE p_family='scenario_edition_prices' OR link.source_id IS NOT NULL
 ) SELECT v,id,d FROM walk
$$;
REVOKE ALL ON FUNCTION source_refresh_private.ancestors(uuid,text,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.choice_positions(p_version uuid)
RETURNS TABLE(choice_id uuid,position integer)
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT c.choice_id,nearest.position FROM public.choices c
 CROSS JOIN LATERAL (
  SELECT o.position FROM source_refresh_private.ancestors(p_version,'choices',c.choice_id) a
  JOIN cms_private.choice_order o ON o.version_id=a.version_id AND o.choice_id=a.row_id ORDER BY a.depth LIMIT 1
 ) nearest WHERE c.version_id=p_version
$$;
REVOKE ALL ON FUNCTION source_refresh_private.choice_positions(uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Historical source editions may lack a price row. A new CMS draft receives
-- the existing effective clothing price (including its established $60 fallback)
-- plus the full provider transport snapshot; authored content is NOT regenerated.
CREATE FUNCTION source_refresh_private.ensure_snapshot(p_version uuid,p_source uuid) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE seed source_refresh_private.bindings; catalog jsonb; price numeric;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND status='draft' AND published_at IS NULL) THEN RAISE EXCEPTION 'SOURCE-COMPAT-SNAPSHOT: new unpublished edition required'; END IF;
 SELECT * INTO STRICT seed FROM source_refresh_private.bindings WHERE locator->>'kind'='clothing' ORDER BY version_id LIMIT 1;
 SELECT p.source_snapshot INTO catalog FROM source_refresh_private.receipts r JOIN public.scenario_edition_prices p ON p.version_id=r.result_version
  JOIN public.content_versions v ON v.version_id=p.version_id WHERE r.changed ORDER BY v.version_number DESC LIMIT 1;
 IF catalog IS NULL THEN SELECT source_snapshot INTO STRICT catalog FROM public.scenario_edition_prices WHERE version_id=seed.version_id; END IF;
 IF EXISTS(SELECT 1 FROM public.scenario_edition_prices WHERE version_id=p_version) THEN
  UPDATE public.scenario_edition_prices SET source_snapshot=catalog WHERE version_id=p_version;
  RETURN;
 END IF;
 price:=public.edition_clothing_cost(p_source);
 INSERT INTO public.scenario_edition_prices VALUES(p_version,price,catalog);
 INSERT INTO source_refresh_private.bindings VALUES(p_version,seed.binding_id,'scenario_edition_prices',p_version,seed.locator,jsonb_build_object('clothing_cost',price),'{}');
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.ensure_snapshot(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION source_refresh_private.resolve_bindings(p_version uuid)
RETURNS TABLE(binding_id uuid,table_name text,row_id uuid,locator jsonb,expected jsonb,guard jsonb)
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE t text; id_column text; r record;
BEGIN
 FOREACH t IN ARRAY ARRAY['jobs','personas','choices','persona_expenses','scenario_fact_copy','scenario_edition_prices'] LOOP
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  FOR r IN EXECUTE format('SELECT DISTINCT %I AS id FROM public.%I WHERE version_id=$1 %s',id_column,t,
   CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) USING p_version LOOP
   RETURN QUERY SELECT DISTINCT ON(b.binding_id) b.binding_id,t,r.id,b.locator,b.expected,b.guard
   FROM source_refresh_private.ancestors(p_version,CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END,r.id) a
   JOIN source_refresh_private.bindings b ON b.version_id=a.version_id AND b.table_name=t AND b.row_id=a.row_id
   ORDER BY b.binding_id,a.depth;
  END LOOP;
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.resolve_bindings(uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Jobs already declare SOC, area, and BLS provenance in the existing editor.
-- Those explicit source coordinates are sufficient initial binding information;
-- no mapping is inferred from job title or household name.
CREATE FUNCTION source_refresh_private.register_wages(p_version uuid,p_catalog jsonb) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE r record; locator jsonb; captured jsonb; bid uuid;
BEGIN
 FOR r IN SELECT j.* FROM public.jobs j WHERE version_id=p_version
  AND wage_source_url ~ '^https://(data[.]bls[.]gov|www[.]bls[.]gov|api[.]bls[.]gov)/'
  AND NOT EXISTS(SELECT 1 FROM source_refresh_private.resolve_bindings(p_version) b WHERE b.table_name='jobs' AND b.row_id=j.job_id
   AND b.guard->>'soc_code'=j.soc_code AND b.guard->>'area_code'=j.area_code) LOOP
  locator:=jsonb_build_object('kind','wage','soc',r.soc_code,'area',r.area_code,'declared_source_url',r.wage_source_url);
  IF source_refresh_private.project(p_catalog,locator) IS NULL THEN CONTINUE; END IF;
  captured:=source_refresh_private.capture(to_jsonb(r),locator); bid:=gen_random_uuid();
  INSERT INTO source_refresh_private.bindings VALUES(p_version,bid,'jobs',r.job_id,locator,captured->'value',captured->'guard');
  INSERT INTO source_refresh_private.observations VALUES(bid,'{}',captured->'value',false);
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.register_wages(uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

-- Seed only deterministic legacy identities whose values can be reconciled with
-- their own immutable source snapshot. Names are frozen locators, not later matching.
-- This writes new private metadata, never source content or a new edition.
DO $source_seed_bindings$
DECLARE v uuid; catalog jsonb; r record; card jsonb; ch jsonb; locator jsonb; candidates jsonb:='[]'; item jsonb; captured jsonb; projected jsonb; kind text; bid uuid;
BEGIN
 SELECT version_id INTO STRICT v FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1;
 SELECT source_snapshot INTO STRICT catalog FROM public.scenario_edition_prices WHERE version_id=v;
 IF catalog->>'revision' IS DISTINCT FROM 'facts-fixes-20261116' OR jsonb_typeof(catalog->'cards') IS DISTINCT FROM 'array'
  OR EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=v AND library_key='D019' AND enabled) THEN RAISE EXCEPTION 'SOURCE-COMPAT-SEED: latest legacy snapshot/D019 retirement not reconciled'; END IF;
 FOR r IN SELECT to_jsonb(c) AS data,c.choice_id AS id,m.library_key,p.name FROM public.choices c JOIN public.scenarios s USING(scenario_id,version_id)
  JOIN public.scenario_library_metadata m USING(scenario_id,version_id) JOIN public.personas p ON p.persona_id=s.persona_intent AND p.version_id=s.version_id
  WHERE c.version_id=v AND m.library_key<>'D019' AND s.scenario_id=md5(v::text||p.persona_id::text||m.library_key)::uuid LOOP
  SELECT value INTO card FROM jsonb_array_elements(catalog->'cards') WHERE value->>'key'=r.library_key;
  FOR ch IN SELECT value FROM jsonb_array_elements(card->'choices') WHERE md5((r.data->>'scenario_id')||(value->>'key'))::uuid=r.id LOOP
   IF r.library_key='D005' AND ch->>'key' NOT IN('PAID','CAC') THEN CONTINUE; END IF;
   locator:=jsonb_build_object('kind',CASE WHEN r.library_key='D005' THEN 'tax_choice' ELSE 'choice' END,'card',r.library_key,'choice',ch->>'key','household',r.name);
   candidates:=candidates||jsonb_build_array(jsonb_build_object('table','choices','id',r.id,'row',r.data,'locator',locator));
  END LOOP;
 END LOOP;
 FOR r IN SELECT to_jsonb(e) AS data,e.expense_id AS id,m.library_key,p.name FROM public.persona_expenses e
  JOIN public.scenario_bill_links l USING(expense_id,version_id) JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  JOIN public.personas p USING(persona_id,version_id) WHERE e.version_id=v AND m.library_key<>'D019' AND e.expense_id=md5(l.scenario_id::text||'bill')::uuid LOOP
  FOREACH kind IN ARRAY ARRAY['expense_amount','expense_fee'] LOOP
   candidates:=candidates||jsonb_build_array(jsonb_build_object('table','persona_expenses','id',r.id,'row',r.data,'locator',jsonb_build_object('kind',kind,'card',r.library_key,'household',r.name)));
  END LOOP;
 END LOOP;
 FOR r IN SELECT to_jsonb(f) AS data,f.scenario_id AS id,m.library_key FROM public.scenario_fact_copy f JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  WHERE f.version_id=v AND f.fact_role='general' AND m.library_key<>'D019' AND (f.semantic_key LIKE 'cpi:%' OR f.semantic_key LIKE 'acs:%' OR f.semantic_key LIKE 'eia:%') LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','scenario_fact_copy','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','fact','card',r.library_key,'semantic_key',r.data->>'semantic_key')));
 END LOOP;
 FOR r IN SELECT to_jsonb(j) AS data,j.job_id AS id FROM public.jobs j WHERE version_id=v LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','jobs','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','wage','soc',r.data->>'soc_code','area',r.data->>'area_code,'declared_source_url',r.data->>'wage_source_url')));
 END LOOP;
 FOR r IN SELECT to_jsonb(p) AS data,p.persona_id AS id,p.name FROM public.personas p WHERE version_id=v AND catalog->'startingBalances' ? name LOOP
  candidates:=candidates||jsonb_build_array(jsonb_build_object('table','personas','id',r.id,'row',r.data,'locator',jsonb_build_object('kind','starting_balance','household',r.name)));
 END LOOP;
 SELECT to_jsonb(p) INTO item FROM public.scenario_edition_prices p WHERE version_id=v;
 candidates:=candidates||jsonb_build_array(jsonb_build_object('table','scenario_edition_prices','id',v,'row',item,'locator',jsonb_build_object('kind','clothing')));
 FOR item IN SELECT value FROM jsonb_array_elements(candidates) LOOP
  captured:=source_refresh_private.capture(item->'row',item->'locator'); projected:=source_refresh_private.project(catalog,item->'locator');
  -- Unreconciled data is a seed blocker, not an excuse to guess/disable a binding.
  IF projected IS NULL OR captured->'value' IS DISTINCT FROM projected->'value' THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-SEED: value mapping requires review for %/%',item->>'table',item->'locator'; END IF;
  bid:=gen_random_uuid();
  INSERT INTO source_refresh_private.bindings VALUES(v,bid,item->>'table',(item->>'id')::uuid,item->'locator',captured->'value',captured->'guard');
  INSERT INTO source_refresh_private.observations VALUES(bid,projected->'clock',projected->'value',false);
 END LOOP;
 IF NOT EXISTS(SELECT 1 FROM source_refresh_private.bindings WHERE locator->>'kind'='clothing') THEN RAISE EXCEPTION 'SOURCE-COMPAT-SEED: no clothing binding'; END IF;
END $source_seed_bindings$;

-- Guard the one replacement with the exact captured hosted definition above.
CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition(p_catalog jsonb) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $source_publisher$
DECLARE source_version uuid; new_version uuid; previous source_refresh_private.receipts; binding record; state source_refresh_private.observations;
 row_data jsonb; captured jsonb; projected jsonb; changes jsonb:='[]'; report jsonb:='[]'; all_bindings jsonb:='[]'; item jsonb; mapped uuid;
 effective_catalog jsonb; source_changed boolean:=false; candidate_card jsonb; prior_card jsonb; cards jsonb; facts jsonb; fact_bindings jsonb:='[]';
 request_hash text; operation text:=coalesce(p_catalog->'_source_request'->>'operation','refresh');
 t text; id_column text; columns_sql text; q text; snapshot jsonb; field record; write_columns text; instant timestamptz; summary text;
 tables text[]:=ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'];
BEGIN
 IF auth.role() IS DISTINCT FROM 'service_role' THEN RAISE EXCEPTION 'Maintenance access required' USING ERRCODE='42501'; END IF;
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Retry publication in READ COMMITTED' USING ERRCODE='40001'; END IF;
 IF jsonb_typeof(p_catalog) IS DISTINCT FROM 'object' OR jsonb_typeof(p_catalog->'cards') IS DISTINCT FROM 'array'
  OR p_catalog->>'revision' IS DISTINCT FROM 'facts-fixes-20261116' OR operation NOT IN('refresh','census-facts','source-fact-repair')
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_catalog->'cards') c WHERE coalesce(c->>'key','') !~ '^D[0-9]{3}$')
  OR EXISTS(SELECT 1 FROM jsonb_array_elements(p_catalog->'cards') c WHERE
   (SELECT count(*) FROM jsonb_array_elements(c->'choices'))<>(SELECT count(DISTINCT ch->>'key') FROM jsonb_array_elements(c->'choices') ch)
   OR (SELECT count(*) FROM jsonb_array_elements(c->'facts'))<>(SELECT count(DISTINCT f->>'role') FROM jsonb_array_elements(c->'facts') f))
  OR (SELECT count(*) FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')))<>(SELECT count(DISTINCT w->>'socCode') FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) w)
  OR (SELECT count(*) FROM jsonb_array_elements(p_catalog->'cards'))<>(SELECT count(DISTINCT c->>'key') FROM jsonb_array_elements(p_catalog->'cards') c) THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-INPUT: unsupported or ambiguous source catalog'; END IF;
 request_hash:=encode(extensions.digest(p_catalog::text,'sha256'),'hex');
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO previous FROM source_refresh_private.receipts WHERE source_refresh_private.receipts.request_hash=publish_scenario_source_edition.request_hash;
 IF FOUND THEN
  IF previous.catalog IS DISTINCT FROM p_catalog THEN RAISE EXCEPTION 'SOURCE-COMPAT-REQUEST: conflicting request hash'; END IF;
  RETURN previous.result_version;
 END IF;
 SELECT version_id INTO STRICT source_version FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1;
 SELECT source_snapshot INTO STRICT effective_catalog FROM public.scenario_edition_prices WHERE version_id=source_version;
 IF p_catalog#>>'{censusFacts,year}' IS NOT NULL AND effective_catalog#>>'{censusFacts,year}' IS NOT NULL
  AND (p_catalog#>>'{censusFacts,year}')::integer<(effective_catalog#>>'{censusFacts,year}')::integer THEN
  RAISE EXCEPTION 'SOURCE-COMPAT-PERIOD: Census release regressed' USING ERRCODE='40001'; END IF;
 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',source_version,'group',source_version) THEN RAISE EXCEPTION 'SOURCE-COMPAT-HEADS: existing selectors disagree'; END IF;
 IF EXISTS(SELECT 1 FROM public.scenario_library_metadata WHERE version_id=source_version AND library_key='D019' AND enabled) THEN RAISE EXCEPTION 'SOURCE-COMPAT-D019: canonical edition reintroduced retired content'; END IF;
 PERFORM source_refresh_private.register_wages(source_version,p_catalog);
 FOR binding IN
  WITH active AS MATERIALIZED(SELECT * FROM source_refresh_private.resolve_bindings(source_version)),
  inactive AS (
   SELECT DISTINCT ON(b.binding_id) b.binding_id,b.table_name,NULL::uuid AS row_id,b.locator,b.expected,b.guard
   FROM source_refresh_private.bindings b JOIN public.content_versions v ON v.version_id=b.version_id
   WHERE v.status='published' AND NOT EXISTS(SELECT 1 FROM active a WHERE a.binding_id=b.binding_id)
   ORDER BY b.binding_id,v.version_number DESC
  ) SELECT * FROM active UNION ALL SELECT * FROM inactive
 LOOP
  IF binding.row_id IS NOT NULL THEN all_bindings:=all_bindings||jsonb_build_array(to_jsonb(binding)); END IF;
  IF operation IN('census-facts','source-fact-repair') AND binding.locator->>'kind'<>'fact' THEN CONTINUE; END IF;
  IF operation='census-facts' AND binding.locator->>'semantic_key' NOT LIKE 'acs:%' THEN CONTINUE; END IF;
  IF binding.locator->>'kind'='fact' THEN fact_bindings:=fact_bindings||jsonb_build_array(to_jsonb(binding)); END IF;
  id_column:=CASE binding.table_name WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  IF binding.row_id IS NOT NULL THEN
   EXECUTE format('SELECT to_jsonb(r) FROM public.%I r WHERE version_id=$1 AND %I=$2 %s',binding.table_name,id_column,
    CASE WHEN binding.table_name='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) INTO STRICT row_data USING source_version,binding.row_id;
   captured:=source_refresh_private.capture(row_data,binding.locator);
  ELSE captured:=jsonb_build_object('value',binding.expected,'guard',binding.guard); END IF;
  SELECT * INTO STRICT state FROM source_refresh_private.observations WHERE binding_id=binding.binding_id;
  IF binding.locator->>'kind'='wage' AND binding.row_id IS NOT NULL AND captured->'guard' IS DISTINCT FROM binding.guard THEN
   UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','old_wage_coordinates_retired'));
   CONTINUE;
  END IF;
  IF binding.locator->>'kind'='wage' AND binding.row_id IS NULL AND NOT EXISTS(
   SELECT 1 FROM jsonb_array_elements(coalesce(p_catalog->'wages','[]')) w WHERE w->>'socCode'=binding.locator->>'soc'
    AND (w->>'sourceUrl'='https://data.bls.gov/timeseries/OEUM'||lpad(binding.locator->>'area',7,'0')||'000000'||replace(binding.locator->>'soc','-','')||'08'
     OR w->>'sourceUrl'=binding.locator->>'declared_source_url')) THEN CONTINUE; END IF;
  projected:=source_refresh_private.project(p_catalog,binding.locator);
  IF projected IS NULL THEN
   IF binding.row_id IS NULL AND binding.locator->>'kind'='wage' THEN CONTINUE; END IF;
   IF state.overridden OR captured->'value' IS DISTINCT FROM binding.expected OR captured->'guard' IS DISTINCT FROM binding.guard THEN
    UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
    report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','authored_override_source_absent'));
    CONTINUE;
   END IF;
   RAISE EXCEPTION 'SOURCE-COMPAT-BINDING-MISSING: bound provider slot absent; fetch a complete compatible catalog';
  END IF;
  -- Reject stale/ambiguous changed inputs atomically; do not save a stale raw
  -- source_snapshot that would poison the worker's next carry-forward baseline.
  -- Census/repair scope is merged into the current financial snapshot below.
  IF projected->'value' IS DISTINCT FROM state.value AND (EXISTS(SELECT 1 FROM jsonb_each(projected->'clock') c WHERE c.value='null'::jsonb)
   OR EXISTS(SELECT 1 FROM jsonb_each(state.clock) c WHERE projected->'clock'->>c.key IS NULL
    OR (projected->'clock'->>c.key)::timestamptz<(c.value#>>'{}')::timestamptz)
   OR (projected->'clock'=state.clock AND projected->'value' IS DISTINCT FROM state.value)
   OR EXISTS(SELECT 1 FROM jsonb_object_keys(projected->'clock') k
    WHERE p_catalog->'freshness'->k->>'observationPeriod' ~ '^[0-9]{4}(-[0-9]{2})?$'
     AND effective_catalog->'freshness'->k->>'observationPeriod' ~ '^[0-9]{4}(-[0-9]{2})?$'
     AND p_catalog->'freshness'->k->>'observationPeriod'<effective_catalog->'freshness'->k->>'observationPeriod')
   OR (binding.locator->>'kind'='wage' AND (projected->'value'->>'wage_year')::integer<(state.value->>'wage_year')::integer)) THEN
   RAISE EXCEPTION 'SOURCE-COMPAT-STALE: source clock/value ordering is ambiguous; fetch current sources again' USING ERRCODE='40001';
  END IF;
  source_changed:=source_changed OR projected->'value' IS DISTINCT FROM state.value;
  FOR field IN SELECT key,value FROM jsonb_each(projected->'clock') LOOP
   IF field.value<>'null'::jsonb AND (state.clock->>field.key IS NULL OR (field.value#>>'{}')::timestamptz>=(state.clock->>field.key)::timestamptz) THEN
    state.clock:=jsonb_set(state.clock,ARRAY[field.key],field.value); END IF;
  END LOOP;
  UPDATE source_refresh_private.observations SET clock=state.clock,value=projected->'value' WHERE binding_id=binding.binding_id;
  IF binding.row_id IS NULL THEN
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','source_only_observation'));
   CONTINUE;
  END IF;
  IF state.overridden OR captured->'value' IS DISTINCT FROM binding.expected OR captured->'guard' IS DISTINCT FROM binding.guard THEN
   UPDATE source_refresh_private.observations SET overridden=true WHERE binding_id=binding.binding_id;
   report:=report||jsonb_build_array(jsonb_build_object('binding',binding.binding_id,'outcome','authored_override_preserved'));
   CONTINUE;
  END IF;
  IF projected->'value' IS DISTINCT FROM binding.expected THEN changes:=changes||jsonb_build_array(to_jsonb(binding)||jsonb_build_object('next',projected->'value')); END IF;
 END LOOP;
 IF jsonb_array_length(all_bindings)=0 THEN RAISE EXCEPTION 'SOURCE-COMPAT-ANCESTRY: no reviewed binding ancestry for canonical edition'; END IF;
 IF jsonb_array_length(changes)=0 AND NOT source_changed THEN
  INSERT INTO source_refresh_private.receipts VALUES(request_hash,source_version,source_version,false,operation,p_catalog,report,clock_timestamp());
  RETURN source_version;
 END IF;
 IF operation='refresh' THEN effective_catalog:=p_catalog;
 ELSE
  -- A fact-only request cannot carry stale finances back into the provider
  -- snapshot. Preserve current cards/choices/bills and splice matched facts only.
  cards:='[]';
  FOR prior_card IN SELECT value FROM jsonb_array_elements(effective_catalog->'cards') LOOP
   SELECT value INTO candidate_card FROM jsonb_array_elements(p_catalog->'cards') WHERE value->>'key'=prior_card->>'key';
   facts:='[]';
   FOR item IN SELECT value FROM jsonb_array_elements(prior_card->'facts') LOOP
    IF item->>'role'='general' AND EXISTS(SELECT 1 FROM jsonb_array_elements(fact_bindings) b WHERE b->'locator'->>'card'=prior_card->>'key' AND b->'locator'->>'semantic_key'=item->>'semantic_key') THEN
     SELECT value INTO item FROM jsonb_array_elements(candidate_card->'facts') WHERE value->>'role'='general' AND value->>'semantic_key'=item->>'semantic_key';
    END IF;
    facts:=facts||jsonb_build_array(item);
   END LOOP;
   cards:=cards||jsonb_build_array(prior_card||jsonb_build_object('facts',facts));
  END LOOP;
  effective_catalog:=effective_catalog||jsonb_build_object('cards',cards,'censusFacts',coalesce(p_catalog->'censusFacts',effective_catalog->'censusFacts'));
  FOR item IN SELECT value FROM jsonb_array_elements(fact_bindings) LOOP
   effective_catalog:=jsonb_set(effective_catalog,ARRAY['freshness','fact:'||(item->'locator'->>'card')],coalesce(p_catalog->'freshness'->('fact:'||(item->'locator'->>'card')),'{}'));
  END LOOP;
 END IF;
 new_version:=gen_random_uuid();
 -- Capture all content in one statement; published source rows are never edited.
 SELECT string_agg(format('SELECT %L AS name,coalesce(jsonb_agg(to_jsonb(r)),''[]''::jsonb) AS rows FROM public.%I r WHERE version_id=$1',x,x),' UNION ALL ') INTO q FROM unnest(tables) x;
 EXECUTE 'SELECT jsonb_object_agg(name,rows) FROM ('||q||') s' INTO snapshot USING source_version;
 summary:=coalesce(p_catalog->'_source_request'->>'change_summary','Automatic source updates preserving authored content');
 IF length(summary)>2000 THEN RAISE EXCEPTION 'SOURCE-COMPAT-SUMMARY: too long'; END IF;
 INSERT INTO public.content_versions(version_id,version_number,status,created_by,created_at,published_at,change_summary,cms_managed)
 SELECT new_version,coalesce(max(version_number),0)+1,'draft',NULL,clock_timestamp(),NULL,summary,false FROM public.content_versions;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'] LOOP
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' ELSE 'support_effect_id' END;
  INSERT INTO source_refresh_private.lineage SELECT new_version,t,(r->>id_column)::uuid,gen_random_uuid() FROM jsonb_array_elements(snapshot->t) r;
 END LOOP;
 FOREACH t IN ARRAY tables LOOP
  SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO columns_sql FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='';
  FOR item IN SELECT value FROM jsonb_array_elements(snapshot->t) LOOP
   item:=jsonb_set(item,'{version_id}',to_jsonb(new_version));
   FOR field IN SELECT a.attname AS column_name,rt.relname AS target FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
    WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1 AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
    UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
    WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
    IF item->>field.column_name IS NOT NULL THEN
     SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
     item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped));
    END IF;
   END LOOP;
   EXECUTE format('INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1)',t,columns_sql,columns_sql,t) USING item;
  END LOOP;
 END LOOP;
 FOR item IN SELECT value FROM jsonb_array_elements(changes) LOOP
  t:=item->>'table_name';
  IF t='scenario_edition_prices' THEN mapped:=new_version;
  ELSE SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END AND source_id=(item->>'row_id')::uuid; END IF;
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  SELECT string_agg(format('%I=(jsonb_populate_record(NULL::public.%I,$3)).%I',key,t,key),',') INTO write_columns FROM jsonb_object_keys(item->'next') key;
  EXECUTE format('UPDATE public.%I SET %s WHERE version_id=$1 AND %I=$2 %s',t,write_columns,id_column,CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) USING new_version,mapped,item->'next';
 END LOOP;
 -- Observation snapshot stays a provider catalog for legacy workers, not an
 -- alternative authored-content catalog. Never render scenarios back from it.
 UPDATE public.scenario_edition_prices SET source_snapshot=effective_catalog WHERE version_id=new_version;
 FOR item IN SELECT value FROM jsonb_array_elements(all_bindings) LOOP
  t:=item->>'table_name';
  IF t='scenario_edition_prices' THEN mapped:=new_version;
  ELSE SELECT draft_id INTO STRICT mapped FROM source_refresh_private.lineage WHERE version_id=new_version AND table_name=CASE WHEN t='scenario_fact_copy' THEN 'scenarios' ELSE t END AND source_id=(item->>'row_id')::uuid; END IF;
  id_column:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_fact_copy' THEN 'scenario_id' ELSE 'version_id' END;
  EXECUTE format('SELECT to_jsonb(r) FROM public.%I r WHERE version_id=$1 AND %I=$2 %s',t,id_column,CASE WHEN t='scenario_fact_copy' THEN 'AND fact_role=''general''' ELSE '' END) INTO STRICT row_data USING new_version,mapped;
  captured:=source_refresh_private.capture(row_data,item->'locator');
  INSERT INTO source_refresh_private.bindings VALUES(new_version,(item->>'binding_id')::uuid,t,mapped,item->'locator',captured->'value',captured->'guard');
 END LOOP;
 -- No four-persona/card-count requirement. The source already passed its own
 -- publication contract; copy its structure and enforce the installed database
 -- constraints on typed source changes. Do not impersonate staff/use CMS permits.
 instant:=greatest(clock_timestamp(),(SELECT max(published_at)+interval '1 microsecond' FROM public.content_versions WHERE status='published'));
 UPDATE public.content_versions SET status='published',published_at=instant WHERE version_id=new_version;
 IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',new_version,'group',new_version) THEN RAISE EXCEPTION 'SOURCE-COMPAT-HEADS: publication selectors disagree'; END IF;
 INSERT INTO source_refresh_private.receipts VALUES(request_hash,source_version,new_version,true,operation,p_catalog,jsonb_build_object('changes',changes,'retained',report),clock_timestamp());
 RETURN new_version;
END $source_publisher$;

-- CREATE OR REPLACE retains the existing owner/ACL. Assert rather than broadening.
DO $source_publisher_acl$
BEGIN
 IF (SELECT pg_get_userbyid(proowner) FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)<>'postgres'
  OR (SELECT proacl::text FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure)
    IS DISTINCT FROM '{postgres=X/postgres,service_role=X/postgres}' THEN RAISE EXCEPTION 'SOURCE-COMPAT-ACL: unexpected publisher ownership/permission'; END IF;
END $source_publisher_acl$;

-- Legacy repair SQL's post-RPC UPDATE must now fail atomically instead of
-- rewriting publication metadata on a new, retried, or no-op returned edition.
CREATE FUNCTION source_refresh_private.freeze_published_version() RETURNS trigger
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
 IF OLD.status='published' AND OLD.published_at IS NOT NULL THEN
  IF TG_OP='DELETE' OR to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN RAISE EXCEPTION 'Published edition metadata is immutable; provide summary before publication'; END IF;
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION source_refresh_private.freeze_published_version() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER source_refresh_freeze_version BEFORE UPDATE OR DELETE ON public.content_versions
FOR EACH ROW EXECUTE FUNCTION source_refresh_private.freeze_published_version();
CREATE TRIGGER source_refresh_receipt_immutable BEFORE UPDATE OR DELETE ON source_refresh_private.receipts
FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
COMMIT;
