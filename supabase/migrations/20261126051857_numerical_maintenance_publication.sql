-- Requires the existing CMS and shared-content-copy extraction. Forward only.
BEGIN;
CREATE TABLE cms_private.maintenance_capabilities (
 version_id uuid PRIMARY KEY, source_version uuid NOT NULL REFERENCES public.content_versions,
 operation_id uuid NOT NULL, transaction_id xid8 NOT NULL
);
CREATE TABLE cms_private.numerical_associations (
 version_id uuid NOT NULL REFERENCES public.content_versions,
 association_id uuid NOT NULL, table_name text NOT NULL, row_id uuid NOT NULL,
 column_name text NOT NULL, source_id uuid NOT NULL, definition jsonb NOT NULL,
 context jsonb NOT NULL, status text NOT NULL CHECK(status IN('confirmed','ambiguous','missing')),
 overridden boolean NOT NULL DEFAULT false, tax_copy_approved boolean NOT NULL DEFAULT false,
 PRIMARY KEY(version_id,association_id), UNIQUE(version_id,table_name,row_id,column_name),
 CHECK((table_name,column_name) IN (('jobs','median_hourly_wage'),('scenario_edition_prices','clothing_cost'),
 ('persona_expenses','amount'),('persona_expenses','late_fee_amount'),('choices','balance_change'),('choices','upfront_cost')))
);
CREATE TABLE cms_private.association_revisions(version_id uuid PRIMARY KEY REFERENCES public.content_versions,revision bigint NOT NULL DEFAULT 0);
CREATE TABLE cms_private.numerical_operations (
 operation_id uuid PRIMARY KEY, source_version uuid NOT NULL REFERENCES public.content_versions,
 result_version uuid NOT NULL REFERENCES public.content_versions, payload jsonb NOT NULL,
 result jsonb NOT NULL, committed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX numerical_operations_source ON cms_private.numerical_operations(source_version);
DO $security$
DECLARE t text;
BEGIN
 FOREACH t IN ARRAY ARRAY['maintenance_capabilities','numerical_associations','association_revisions','numerical_operations'] LOOP
 EXECUTE format('ALTER TABLE cms_private.%I ENABLE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON cms_private.%I FROM PUBLIC,anon,authenticated,service_role',t);
 END LOOP;
END $security$;
ALTER TABLE cms_private.workspaces ADD COLUMN maintenance boolean NOT NULL DEFAULT false,
 ALTER COLUMN created_by DROP NOT NULL,
 ADD CONSTRAINT workspace_principal CHECK(maintenance=(created_by IS NULL));
ALTER TABLE cms_private.publications ADD COLUMN principal text NOT NULL DEFAULT 'staff' CHECK(principal IN('staff','maintenance')),
 ALTER COLUMN actor DROP NOT NULL,
 ADD CONSTRAINT publication_principal CHECK((principal='maintenance')=(actor IS NULL));
ALTER TABLE cms_private.publication_permits ALTER COLUMN actor DROP NOT NULL;

CREATE FUNCTION cms_private.require_content_actor(p_version uuid) RETURNS void
LANGUAGE plpgsql STABLE SET search_path='' AS $$
BEGIN
 IF auth.role()='service_role' AND EXISTS(SELECT 1 FROM cms_private.maintenance_capabilities
 WHERE version_id=p_version AND transaction_id=pg_current_xact_id()) THEN RETURN; END IF;
 PERFORM cms_private.require_staff();
END $$;
REVOKE ALL ON FUNCTION cms_private.require_content_actor(uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Share the existing copy, validator and publication implementation, not a parallel
-- controller. All public staff wrappers retain an unconditional staff check.
DO $extract$
DECLARE d text; n text;
BEGIN
 FOREACH n IN ARRAY ARRAY['cms_private.version_guard()','cms_private.content_guard()'] LOOP
 d:=pg_get_functiondef(n::regprocedure);
 IF position('PERFORM cms_private.require_staff();' IN d)=0 THEN RAISE EXCEPTION 'Maintenance guard extraction drift: %',n; END IF;
 d:=replace(d,'PERFORM cms_private.require_staff();',CASE WHEN n='cms_private.content_guard()'
 THEN 'PERFORM cms_private.require_content_actor(v);'
 ELSE 'PERFORM cms_private.require_content_actor(CASE WHEN TG_OP=''DELETE'' THEN OLD.version_id ELSE NEW.version_id END);' END);
 IF n='cms_private.version_guard()' THEN
 d:=replace(d,' IF TG_OP=''INSERT'' THEN',' IF TG_OP=''INSERT'' THEN IF NOT NEW.cms_managed THEN RAISE EXCEPTION ''Edition creation requires shared CMS publication lifecycle''; END IF;');
 d:=replace(d,' IF TG_OP=''UPDATE'' AND NEW.status=''published'' THEN',' IF TG_OP=''UPDATE'' AND NEW.status=''published'' AND NOT OLD.cms_managed THEN RAISE EXCEPTION ''Legacy draft publication is retired''; END IF; IF OLD.status=''published'' OR OLD.published_at IS NOT NULL THEN RAISE EXCEPTION ''Published editions are immutable''; END IF; IF TG_OP=''UPDATE'' AND NEW.status=''published'' THEN');
 ELSE
 d:=replace(d,'  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND cms_managed) THEN',
 '  IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND (status=''published'' OR published_at IS NOT NULL)) THEN RAISE EXCEPTION ''Published content is immutable''; END IF; IF EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=v AND cms_managed) THEN');
 END IF;
 d:=replace(d,'permit.actor=auth.uid()' ,'permit.actor IS NOT DISTINCT FROM auth.uid()');
 EXECUTE d;
 END LOOP;
 d:=pg_get_functiondef('cms_private.copy_content_graph(uuid,uuid,jsonb)'::regprocedure);
 d:=replace(d,'PERFORM cms_private.require_staff();','PERFORM cms_private.require_content_actor(p_target);'); EXECUTE d;
 d:=pg_get_functiondef('public.cms_create_draft(uuid,text,uuid)'::regprocedure);
 d:=replace(d,'public.cms_create_draft','cms_private.create_content_draft');
 d:=replace(d,'PERFORM cms_private.require_staff();', $actor$IF auth.role()='service_role' THEN
  SELECT version_id INTO STRICT v FROM cms_private.maintenance_capabilities WHERE source_version=p_source AND transaction_id=pg_current_xact_id();
  PERFORM cms_private.require_content_actor(v);
 ELSE PERFORM cms_private.require_staff(); v:=gen_random_uuid(); END IF;$actor$);
 IF position('VALUES(gen_random_uuid(),1,' IN d)=0 THEN RAISE EXCEPTION 'Draft identity extraction drift'; END IF;
 d:=replace(d,'VALUES(gen_random_uuid(),1,','VALUES(v,1,');
 d:=replace(d,'VALUES(v,p_source,btrim(p_name),auth.uid(),p_request);',
 'VALUES(v,p_source,btrim(p_name),auth.uid(),p_request); UPDATE cms_private.workspaces SET maintenance=true WHERE version_id=v AND created_by IS NULL;');
 -- The workspace principal must be supplied at INSERT, before its CHECK executes.
 d:=replace(d,'created_by,request_id) VALUES(v,p_source,btrim(p_name),auth.uid(),p_request); UPDATE cms_private.workspaces SET maintenance=true WHERE version_id=v AND created_by IS NULL;',
 'created_by,request_id,maintenance) VALUES(v,p_source,btrim(p_name),auth.uid(),p_request,auth.role()=''service_role'');');
 d:=replace(d,' RETURN v;',' PERFORM cms_private.copy_associations(p_source,v); RETURN v;');
 EXECUTE d;
 d:=pg_get_functiondef('public.cms_publication_preflight(uuid)'::regprocedure);
 d:=replace(d,'public.cms_publication_preflight','cms_private.content_preflight');
 d:=replace(d,'cms-publication-v2','cms-shared-publication-v1');
 d:=replace(d,'IF NOT EXISTS(SELECT 1 FROM public.personas WHERE version_id=p_version) THEN','IF (SELECT count(*) FROM public.personas WHERE version_id=p_version)<2 THEN');
 d:=replace(d,'PERFORM cms_private.require_staff();','PERFORM cms_private.require_content_actor(p_version);');
 d:=replace(d,'publication_finding(''PUB-HISTORY'',violations,','publication_finding(''PUB-HISTORY'',jsonb_build_array(jsonb_build_object(''dependent_table'',x.conrelid::regclass::text,''dependent_count'',jsonb_array_length(violations))),');
 -- Inspect private runtime FKs too; private CMS configuration is excluded below.
 d:=replace(d,' AND c.connamespace=''public''::regnamespace','');
 EXECUTE d;
 d:=pg_get_functiondef('public.cms_publish_draft(uuid,integer,uuid,text,jsonb)'::regprocedure);
 d:=replace(d,'public.cms_publish_draft','cms_private.publish_content_draft');
 d:=replace(d,'cms-publication-v2','cms-shared-publication-v1');
 d:=replace(d,'PERFORM cms_private.require_staff();','PERFORM cms_private.require_content_actor(p_version);');
 d:=replace(d,'public.cms_publication_preflight(p_version)','cms_private.content_preflight(p_version)');
 IF position('INSERT INTO cms_private.publications VALUES(' IN d)=0 THEN RAISE EXCEPTION 'Publication extraction drift'; END IF;
 d:=replace(d,'INSERT INTO cms_private.publications VALUES(',
 'INSERT INTO cms_private.publications(version_id,request_id,actor,saved_revision,validator,heads,published_at,report,payload,result) VALUES(');
 d:=replace(d,'''validator'',p_validator);','''validator'',p_validator,''principal'',CASE WHEN w.maintenance THEN ''maintenance'' ELSE ''staff'' END);');
 d:=replace(d,'clock_timestamp();','greatest(clock_timestamp(),(SELECT max(published_at)+interval ''1 microsecond'' FROM public.content_versions WHERE status=''published''));');
 -- Explicit principal is inserted atomically; no temporary staff impersonation.
 d:=replace(d,'report,payload,result) VALUES(p_version,p_request,auth.uid(),w.revision,p_validator,p_heads,instant,report,payload,result);',
 'report,payload,result,principal) VALUES(p_version,p_request,auth.uid(),w.revision,p_validator,p_heads,instant,report,payload,result,CASE WHEN w.maintenance THEN ''maintenance'' ELSE ''staff'' END);');
 EXECUTE d;
 d:=pg_get_functiondef('cms_private.publication_rule(text)'::regprocedure);
 d:=replace(d,'At least one persona can be offered;','At least two personas must be offered;'); EXECUTE d;
 -- Match the existing main six-occurrence individual bill schedule; the
 -- database publication collision guard remains unchanged and stricter.
 d:=pg_get_functiondef('cms_private.publication_route(uuid,uuid,integer)'::regprocedure);
 d:=replace(d,'SELECT 1 FROM public.persona_expenses e WHERE e.version_id=v AND e.persona_id=p AND e.first_due_day<=d
 AND (e.first_due_day=d OR (e.repeat_interval_days IS NOT NULL AND (d-e.first_due_day)%nullif(e.repeat_interval_days,0)=0)))',
 'SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE e.due_day=d)'); EXECUTE d;
 d:=pg_get_functiondef('cms_private.publication_events(uuid)'::regprocedure);
 d:=replace(d,'SELECT l.scenario_id,e.persona_id,d,h,''bill:''||e.expense_id::text FROM public.persona_expenses e
 JOIN public.scenario_bill_links l ON l.expense_id=e.expense_id AND l.version_id=v
 CROSS JOIN LATERAL generate_series(e.first_due_day::integer,30,coalesce(nullif(e.repeat_interval_days,0)::integer,31)) d
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE e.version_id=v',
 'SELECT l.scenario_id,p.persona_id,e.due_day,h,''bill:''||e.expense_id::text FROM public.personas p
 CROSS JOIN LATERAL public.capped_bill_schedule(p.persona_id,v) e
 JOIN public.scenario_bill_links l ON l.expense_id=e.expense_id AND l.version_id=v
 CROSS JOIN (VALUES(2),(3)) branches(h) WHERE p.version_id=v'); EXECUTE d;
END $extract$;
REVOKE ALL ON FUNCTION cms_private.create_content_draft(uuid,text,uuid),cms_private.content_preflight(uuid),
 cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb) FROM PUBLIC,anon,authenticated,service_role;
CREATE OR REPLACE FUNCTION public.cms_create_draft(p_source uuid,p_name text,p_request uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN PERFORM cms_private.require_staff(); RETURN cms_private.create_content_draft(p_source,p_name,p_request); END $$;
CREATE OR REPLACE FUNCTION public.cms_publication_preflight(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 IF NOT EXISTS(SELECT 1 FROM public.content_versions WHERE version_id=p_version AND status='draft' AND published_at IS NULL) THEN
 RAISE EXCEPTION 'Unpublished CMS draft required'; END IF;
 RETURN cms_private.content_preflight(p_version);
END $$;
CREATE OR REPLACE FUNCTION public.cms_publish_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN PERFORM cms_private.require_staff(); RETURN cms_private.publish_content_draft(p_version,p_revision,p_request,p_validator,p_heads); END $$;

CREATE FUNCTION cms_private.content_snapshot(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE q text; result jsonb;
BEGIN
 SELECT string_agg(format('SELECT %L name,coalesce(jsonb_agg(to_jsonb(r) ORDER BY to_jsonb(r)::text),''[]''::jsonb) rows FROM public.%I r WHERE version_id=$1',t,t),' UNION ALL ')
 INTO q FROM unnest(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices']) t;
 EXECUTE 'SELECT jsonb_object_agg(name,rows) FROM ('||q||') s' INTO result USING p_version;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION cms_private.content_snapshot(uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION cms_private.content_row(p_version uuid,p_table text,p_row uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE key text; result jsonb;
BEGIN
 key:=CASE p_table WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id'
 WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'scenario_edition_prices' THEN 'version_id' END;
 IF key IS NULL THEN RAISE EXCEPTION 'Unsupported numerical destination'; END IF;
 EXECUTE format('SELECT to_jsonb(r) FROM public.%I r WHERE version_id=$1 AND %I=$2',p_table,key) INTO STRICT result USING p_version,p_row;
 RETURN result;
END $$;
REVOKE ALL ON FUNCTION cms_private.content_row(uuid,text,uuid) FROM PUBLIC,anon,authenticated,service_role;

-- Staff explicitly confirms an association on an unpublished workspace. No seed
-- is inferred from catalog presence, display names, prices or matching text.
CREATE FUNCTION public.cms_confirm_numerical_association(p_version uuid,p_revision integer,p_association uuid,p_table text,p_row uuid,p_column text,p_source uuid,p_definition jsonb,p_tax_copy_approved boolean DEFAULT false)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE r jsonb; revision bigint;
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM 1 FROM cms_private.workspaces w JOIN public.content_versions v USING(version_id)
 WHERE w.version_id=p_version AND w.revision=p_revision AND v.status='draft' AND v.published_at IS NULL FOR UPDATE OF w;
 IF NOT FOUND THEN RAISE EXCEPTION 'Stale or unavailable CMS draft' USING ERRCODE='40001'; END IF;
 IF p_source IS NULL OR p_association IS NULL OR jsonb_typeof(p_definition) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Explicit source association required'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.numerical_associations WHERE version_id=p_version AND source_id=p_source AND association_id<>p_association AND definition IS DISTINCT FROM p_definition) THEN RAISE EXCEPTION 'Source identity has inconsistent definitions'; END IF;
 r:=cms_private.content_row(p_version,p_table,p_row);
 IF p_tax_copy_approved AND p_table='choices' AND r->>'response_text' ~ '\$[[:space:]]*[0-9]' THEN RAISE EXCEPTION 'Amount-neutral approved response required'; END IF;
 IF p_definition->>'kind'='tax' AND p_definition->>'formula'='refund' AND (r->>'upfront_cost')::numeric>0 THEN RAISE EXCEPTION 'Paid tax choice requires the approved net-refund formula'; END IF;
 IF p_definition->>'contract' IS DISTINCT FROM 'numerical-provider-v1'
 OR (p_definition->>'kind'<>'wage' AND jsonb_typeof(p_definition->'calculation') IS DISTINCT FROM 'object')
 OR p_definition->>'kind' NOT IN ('wage','rent','slot','tax') OR p_definition->>'kind' IS NULL
 OR (p_definition ? 'sign' AND p_definition->>'sign' NOT IN ('1','-1'))
 OR (p_table='jobs' AND p_definition->>'kind'<>'wage')
 OR (p_table='scenario_edition_prices' AND (p_definition->>'kind'<>'slot' OR p_definition->>'key' IS DISTINCT FROM 'clothing'))
 OR (p_column='late_fee_amount' AND (p_definition->>'kind'<>'slot' OR p_definition->>'key' NOT LIKE '%:fee'))
 OR (p_definition->>'kind'='tax' AND (p_table<>'choices' OR coalesce(p_definition->>'sign','1')<>'1'
 OR coalesce(p_definition->>'formula','') NOT IN ('refund','refund-minus-fee','preparation-fee')
 OR (p_definition->>'formula' IN ('refund','refund-minus-fee') AND (p_column<>'balance_change' OR p_definition->>'key' NOT LIKE 'tax:%'))
 OR (p_definition->>'formula'='preparation-fee' AND (p_column<>'upfront_cost' OR p_definition->>'key' IS DISTINCT FROM 'tax-fee'))))
 OR (p_definition->>'kind'='wage' AND (p_table<>'jobs' OR p_column<>'median_hourly_wage' OR p_definition->>'soc' IS DISTINCT FROM r->>'soc_code' OR p_definition->>'area' IS DISTINCT FROM r->>'area_code'))
 OR (p_definition->>'kind'='rent' AND (p_table<>'persona_expenses' OR p_column<>'amount' OR nullif(p_definition->>'profile','') IS NULL))
 OR (p_definition->>'kind' IN ('slot','tax') AND nullif(p_definition->>'key','') IS NULL)
 OR (p_definition->>'key' LIKE 'tax%' AND p_definition->>'kind'<>'tax')
 THEN RAISE EXCEPTION 'Invalid explicit calculation coordinates'; END IF;
 INSERT INTO cms_private.numerical_associations VALUES(p_version,p_association,p_table,p_row,p_column,p_source,p_definition,r-'created_at','confirmed',false,p_tax_copy_approved)
 ON CONFLICT(version_id,association_id) DO UPDATE SET table_name=excluded.table_name,row_id=excluded.row_id,column_name=excluded.column_name,source_id=excluded.source_id,
 definition=excluded.definition,context=excluded.context,status='confirmed',overridden=false,tax_copy_approved=excluded.tax_copy_approved;
 INSERT INTO cms_private.association_revisions VALUES(p_version,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1 RETURNING association_revisions.revision INTO revision;
 UPDATE cms_private.workspaces SET revision=workspaces.revision+1 WHERE version_id=p_version;
 RETURN revision;
END $$;
REVOKE ALL ON FUNCTION public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean) FROM PUBLIC,anon,service_role;
GRANT EXECUTE ON FUNCTION public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean) TO authenticated;

CREATE FUNCTION cms_private.track_numerical_override() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a cms_private.numerical_associations; old_row jsonb:=to_jsonb(OLD); new_row jsonb:=to_jsonb(NEW);
BEGIN
 IF EXISTS(SELECT 1 FROM cms_private.maintenance_capabilities WHERE version_id=NEW.version_id AND transaction_id=pg_current_xact_id()) THEN RETURN NEW; END IF;
 FOR a IN SELECT * FROM cms_private.numerical_associations WHERE version_id=NEW.version_id AND table_name=TG_TABLE_NAME LOOP
 IF cms_private.content_row(NEW.version_id,TG_TABLE_NAME,a.row_id) IS NOT DISTINCT FROM new_row THEN
  IF old_row->a.column_name IS DISTINCT FROM new_row->a.column_name THEN UPDATE cms_private.numerical_associations SET overridden=true WHERE version_id=a.version_id AND association_id=a.association_id; END IF;
  IF (old_row->>'persona_id') IS DISTINCT FROM (new_row->>'persona_id') OR (old_row->>'soc_code') IS DISTINCT FROM (new_row->>'soc_code') OR (old_row->>'area_code') IS DISTINCT FROM (new_row->>'area_code') OR (old_row->>'scenario_id') IS DISTINCT FROM (new_row->>'scenario_id') THEN
   UPDATE cms_private.numerical_associations SET status='ambiguous' WHERE version_id=a.version_id AND association_id=a.association_id; END IF;
  IF old_row->>'response_text' IS DISTINCT FROM new_row->>'response_text' THEN
   UPDATE cms_private.numerical_associations SET tax_copy_approved=false WHERE version_id=a.version_id AND association_id=a.association_id;
  END IF;
 END IF;
 END LOOP;
 IF old_row IS DISTINCT FROM new_row THEN
 INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.track_numerical_override() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER cms_numerical_override AFTER UPDATE ON public.jobs FOR EACH ROW EXECUTE FUNCTION cms_private.track_numerical_override();
CREATE TRIGGER cms_numerical_override AFTER UPDATE ON public.choices FOR EACH ROW EXECUTE FUNCTION cms_private.track_numerical_override();
CREATE TRIGGER cms_numerical_override AFTER UPDATE ON public.persona_expenses FOR EACH ROW EXECUTE FUNCTION cms_private.track_numerical_override();
CREATE TRIGGER cms_numerical_override AFTER UPDATE ON public.scenario_edition_prices FOR EACH ROW EXECUTE FUNCTION cms_private.track_numerical_override();

CREATE FUNCTION cms_private.copy_associations(p_source uuid,p_target uuid) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_content_actor(p_target);
 INSERT INTO cms_private.numerical_associations
 SELECT p_target,a.association_id,a.table_name,CASE WHEN a.table_name='scenario_edition_prices' THEN p_target ELSE l.draft_id END,
 a.column_name,a.source_id,a.definition,a.context,a.status,a.overridden,a.tax_copy_approved
 FROM cms_private.numerical_associations a LEFT JOIN cms_private.lineage l
 ON l.version_id=p_target AND l.table_name=a.table_name AND l.source_id=a.row_id
 WHERE a.version_id=p_source AND (l.draft_id IS NOT NULL OR a.table_name='scenario_edition_prices');
 INSERT INTO cms_private.association_revisions VALUES(p_target,coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_source),0));
END $$;
REVOKE ALL ON FUNCTION cms_private.copy_associations(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE TABLE cms_private.numerical_observations (
 observation_id uuid PRIMARY KEY, source_id uuid NOT NULL, value_cents bigint NOT NULL,
 provenance jsonb NOT NULL, recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 CHECK(abs(value_cents)<1000000000000), CHECK(jsonb_typeof(provenance)='object')
);
CREATE TABLE cms_private.numerical_effects (
 version_id uuid NOT NULL REFERENCES public.content_versions,association_id uuid NOT NULL,
 observation_id uuid NOT NULL REFERENCES cms_private.numerical_observations,
 before_cents bigint NOT NULL,after_cents bigint NOT NULL,
 PRIMARY KEY(version_id,association_id)
);
ALTER TABLE cms_private.numerical_observations ENABLE ROW LEVEL SECURITY;
ALTER TABLE cms_private.numerical_effects ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON cms_private.numerical_observations,cms_private.numerical_effects FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER observations_immutable BEFORE UPDATE OR DELETE ON cms_private.numerical_observations FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE TRIGGER operations_immutable BEFORE UPDATE OR DELETE ON cms_private.numerical_operations FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE TRIGGER effects_immutable BEFORE UPDATE OR DELETE ON cms_private.numerical_effects FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();

CREATE FUNCTION cms_private.require_maintenance() RETURNS void LANGUAGE plpgsql STABLE SET search_path='' AS $$
BEGIN
 IF current_setting('transaction_isolation')<>'read committed' THEN RAISE EXCEPTION 'Maintenance requires READ COMMITTED' USING ERRCODE='40001'; END IF;
 IF auth.role() IS DISTINCT FROM 'service_role' OR auth.uid() IS NOT NULL THEN
 RAISE EXCEPTION 'Dedicated maintenance principal required' USING ERRCODE='42501'; END IF;
END $$;
REVOKE ALL ON FUNCTION cms_private.require_maintenance() FROM PUBLIC,anon,authenticated,service_role;

-- Keep wage freshness in observation history, not the authored wage_year column.
CREATE FUNCTION cms_private.minimum_wage_year(p_version uuid,p_source uuid,p_definition jsonb) RETURNS integer
LANGUAGE sql STABLE SET search_path='' AS $$
 WITH RECURSIVE ancestry(version_id) AS (
 SELECT p_version UNION SELECT w.source_version FROM ancestry a JOIN cms_private.workspaces w USING(version_id)
 ) SELECT max((o->'provenance'->>'period')::integer)
 FROM ancestry a JOIN cms_private.numerical_operations op ON op.source_version=a.version_id
 CROSS JOIN LATERAL jsonb_array_elements(op.payload->'observations') o
 WHERE o->>'source_id'=p_source::text AND o->'provenance'->'association_definition'=p_definition
 AND o->'provenance'->>'period' ~ '^[0-9]{4}$'
$$;
REVOKE ALL ON FUNCTION cms_private.minimum_wage_year(uuid,uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION public.numerical_refresh_state() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v uuid; heads jsonb;
BEGIN
 PERFORM cms_private.require_maintenance(); heads:=cms_private.publication_heads();
 IF heads->>'individual' IS DISTINCT FROM heads->>'group' OR heads->>'individual' IS NULL THEN RAISE EXCEPTION 'Publication heads disagree'; END IF;
 v:=(heads->>'individual')::uuid;
 RETURN jsonb_build_object('contract','cms-numerical-v1','source_version',v,
 'association_revision',coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=v),0),
 'associations',coalesce((SELECT jsonb_agg(to_jsonb(a)||jsonb_build_object('minimum_wage_year',CASE WHEN a.definition->>'kind'='wage' THEN cms_private.minimum_wage_year(v,a.source_id,a.definition) END,'effective_cents',CASE WHEN a.status='confirmed' THEN ((cms_private.content_row(v,a.table_name,a.row_id)->>a.column_name)::numeric*100)::bigint END,'requires_tax_copy_approval',CASE WHEN a.status='confirmed' THEN NOT a.tax_copy_approved AND (a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(v,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]')) ELSE false END)) FROM cms_private.numerical_associations a WHERE version_id=v),'[]'));
END $$;
REVOKE ALL ON FUNCTION public.numerical_refresh_state() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.numerical_refresh_state() TO service_role;

-- Compare the complete copied rows, not just counts. The expected graph is the
-- original snapshot remapped through lineage, plus the exact approved effects.
CREATE FUNCTION cms_private.verify_numerical_graph(p_source jsonb,p_target uuid) RETURNS void
LANGUAGE plpgsql SET search_path='' AS $$
DECLARE t text; item jsonb; field record; mapped uuid; expected jsonb; actual jsonb; generated text[]; effect record;
BEGIN
 IF EXISTS(
 (SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target)
 EXCEPT ALL SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target)
 UNION ALL
 (SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target EXCEPT ALL
 SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target))) THEN RAISE EXCEPTION 'PRESERVATION: choice order mismatch'; END IF;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'] LOOP
 expected:='[]';
 SELECT coalesce(array_agg(attname::text),'{}') INTO generated FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attgenerated<>'' AND NOT attisdropped;
 FOR item IN SELECT value FROM jsonb_array_elements(p_source->t) LOOP
 item:=jsonb_set(item,'{version_id}',to_jsonb(p_target));
 FOR field IN SELECT a.attname column_name,rt.relname target FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
 JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
 WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1
 AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
 UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
 WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
 IF item->>field.column_name IS NOT NULL THEN
 SELECT draft_id INTO STRICT mapped FROM cms_private.lineage WHERE version_id=p_target AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
 item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped)); END IF;
 END LOOP;
 FOR effect IN SELECT a.row_id,a.column_name,e.after_cents FROM cms_private.numerical_effects e JOIN cms_private.numerical_associations a USING(version_id,association_id) WHERE e.version_id=p_target AND a.table_name=t LOOP
 IF cms_private.content_row(p_target,t,effect.row_id) @> jsonb_build_object(CASE t WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END,
 item->(CASE t WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END)) THEN
 item:=jsonb_set(item,ARRAY[effect.column_name],to_jsonb(effect.after_cents/100.0)); END IF;
 END LOOP;
 expected:=expected||jsonb_build_array(item-generated);
 END LOOP;
 EXECUTE format('SELECT coalesce(jsonb_agg(to_jsonb(r)-$2),''[]'') FROM public.%I r WHERE version_id=$1',t) INTO actual USING p_target,generated;
 -- JSONB numeric equality ignores harmless numeric scale; text sorting would
 -- mispair equal-valued rows whose numeric columns have different scales.
 IF EXISTS((SELECT value FROM jsonb_array_elements(expected) EXCEPT ALL SELECT value FROM jsonb_array_elements(actual))
 UNION ALL (SELECT value FROM jsonb_array_elements(actual) EXCEPT ALL SELECT value FROM jsonb_array_elements(expected)))
 THEN RAISE EXCEPTION 'PRESERVATION: graph mismatch in %',t; END IF;
 END LOOP;
END $$;
REVOKE ALL ON FUNCTION cms_private.verify_numerical_graph(jsonb,uuid) FROM PUBLIC,anon,authenticated,service_role;

-- This is the sole service-role edition publication entry point. Legacy catalog
-- payloads fail closed. Destinations and ownership are resolved from stored staff
-- associations, never caller-supplied row IDs, names, text, or matching amounts.
CREATE OR REPLACE FUNCTION public.publish_scenario_source_edition(p_catalog jsonb) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE source uuid; target uuid; operation uuid; prior cms_private.numerical_operations; a cms_private.numerical_associations;
 o jsonb; snapshot jsonb; changes jsonb:='[]'; change jsonb; before_value numeric; cents bigint; mapped uuid; key text; affected integer; report jsonb; result jsonb; heads jsonb;
BEGIN
 PERFORM cms_private.require_maintenance();
 IF p_catalog->>'contract' IS DISTINCT FROM 'cms-numerical-v1' OR jsonb_typeof(p_catalog->'observations') IS DISTINCT FROM 'array'
 OR p_catalog-ARRAY['contract','request_id','source_version','association_revision','observations']<>'{}' THEN RAISE EXCEPTION 'Numerical refresh contract required; catalog publication retired'; END IF;
 operation:=(p_catalog->>'request_id')::uuid; source:=(p_catalog->>'source_version')::uuid;
 IF operation IS NULL OR source IS NULL THEN RAISE EXCEPTION 'Operation and source identity required'; END IF;
 PERFORM set_config('lock_timeout','5s',true); PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;
 IF FOUND THEN
 IF prior.payload IS DISTINCT FROM p_catalog THEN RAISE EXCEPTION 'Operation identity reused with different input'; END IF;
 RETURN prior.result_version; END IF;
 heads:=cms_private.publication_heads();
 IF heads IS DISTINCT FROM jsonb_build_object('individual',source,'group',source)
 OR (p_catalog->>'association_revision')::bigint IS DISTINCT FROM coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=source),0)
 THEN RAISE EXCEPTION 'Stale numerical refresh plan' USING ERRCODE='40001'; END IF;
 FOR o IN SELECT value FROM jsonb_array_elements(p_catalog->'observations') LOOP
 IF o->>'observation_id' IS NULL OR o->>'source_id' IS NULL OR jsonb_typeof(o->'provenance') IS DISTINCT FROM 'object'
 OR ((o->>'value_cents') ~ '^-?[0-9]+$') IS NOT TRUE THEN RAISE EXCEPTION 'Invalid observation'; END IF;
 INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,(o->>'source_id')::uuid,(o->>'value_cents')::bigint,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid AND source_id=(o->>'source_id')::uuid AND value_cents=(o->>'value_cents')::bigint AND provenance=o->'provenance') THEN RAISE EXCEPTION 'Observation identity reused'; END IF;
 END LOOP;
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_catalog->'observations') entry GROUP BY entry->>'source_id' HAVING count(*)>1) THEN RAISE EXCEPTION 'Duplicate source observation'; END IF;
 FOR a IN SELECT * FROM cms_private.numerical_associations WHERE version_id=source AND status='confirmed' AND NOT overridden ORDER BY association_id LOOP
 SELECT value INTO o FROM jsonb_array_elements(p_catalog->'observations') WHERE value->>'source_id'=a.source_id::text;
 IF NOT FOUND THEN CONTINUE; END IF;
 IF o->'provenance'->'association_definition' IS DISTINCT FROM a.definition THEN RAISE EXCEPTION 'Observation calculation contract differs from association'; END IF;
 IF a.definition->>'kind'='wage' AND ((o->'provenance'->>'period') ~ '^[0-9]{4}$') IS NOT TRUE THEN RAISE EXCEPTION 'Wage observation year required'; END IF;
 IF a.definition->>'kind'='wage' AND ((o->'provenance'->>'period')::integer>extract(year FROM clock_timestamp()) OR (o->'provenance'->>'period')::integer<coalesce((cms_private.content_row(source,a.table_name,a.row_id)->>'wage_year')::integer,0)) THEN RAISE EXCEPTION 'Invalid wage observation year'; END IF;
 IF a.definition->>'kind'='wage' AND (o->'provenance'->>'period')::integer < cms_private.minimum_wage_year(source,a.source_id,a.definition) THEN RAISE EXCEPTION 'Wage observation predates accepted source history'; END IF;
 -- Tax calculations are mixed ownership until the associated response copy has
 -- explicit staff approval. No refresh ever rewrites the response text.
 IF NOT a.tax_copy_approved AND (a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(source,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]')) THEN CONTINUE; END IF;
 -- Paid tax projection needs both explicitly approved net/fee associations
 -- and observations. A missing/overridden side disables the pair, not the run.
 IF a.definition->>'kind'='tax' AND a.definition->>'formula' IN ('refund-minus-fee','preparation-fee') AND NOT EXISTS(
 SELECT 1 FROM cms_private.numerical_associations paired JOIN jsonb_array_elements(p_catalog->'observations') observed
 ON observed->>'source_id'=paired.source_id::text AND observed->'provenance'->'association_definition'=paired.definition
 WHERE paired.version_id=source AND paired.table_name='choices' AND paired.row_id=a.row_id
 AND paired.status='confirmed' AND NOT paired.overridden AND paired.tax_copy_approved
 AND paired.definition->>'formula'=CASE a.definition->>'formula' WHEN 'refund-minus-fee' THEN 'preparation-fee' ELSE 'refund-minus-fee' END
 AND CASE a.definition->>'formula' WHEN 'refund-minus-fee' THEN a.definition->'calculation'->'fee'=paired.definition->'calculation'
 ELSE paired.definition->'calculation'->'fee'=a.definition->'calculation' END) THEN CONTINUE; END IF;
 cents:=(o->>'value_cents')::bigint;
 IF abs(cents)>=1000000000000 OR (a.column_name<>'balance_change' AND cents<0) OR (a.column_name='clothing_cost' AND cents=0) THEN RAISE EXCEPTION 'Invalid numerical projection'; END IF;
 before_value:=(cms_private.content_row(source,a.table_name,a.row_id)->>a.column_name)::numeric;
 IF before_value IS NULL OR NOT cms_private.publication_money(before_value) THEN RAISE EXCEPTION 'Invalid effective value'; END IF;
 IF before_value*100<>cents THEN changes:=changes||jsonb_build_array(jsonb_build_object('association_id',a.association_id,'before',(before_value*100)::bigint,'after',cents,'observation',o->>'observation_id')); END IF;
 END LOOP;
 IF jsonb_array_length(changes)=0 THEN
 result:=jsonb_build_object('status','unchanged','version_id',source);
 INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,source,p_catalog,result);
 RETURN source; END IF;
 snapshot:=cms_private.content_snapshot(source); target:=gen_random_uuid();
 INSERT INTO cms_private.maintenance_capabilities VALUES(target,source,operation,pg_current_xact_id());
 target:=cms_private.create_content_draft(source,'Automatic numerical refresh',operation);
 FOR change IN SELECT value FROM jsonb_array_elements(changes) LOOP
 SELECT * INTO STRICT a FROM cms_private.numerical_associations WHERE version_id=target AND association_id=(change->>'association_id')::uuid;
 key:=CASE a.table_name WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END;
 EXECUTE format('UPDATE public.%I SET %I=$1 WHERE version_id=$2 AND %I=$3',a.table_name,a.column_name,key) USING round((change->>'after')::numeric/100,2),target,a.row_id;
 GET DIAGNOSTICS affected=ROW_COUNT; IF affected<>1 THEN RAISE EXCEPTION 'Missing projection destination'; END IF;
 INSERT INTO cms_private.numerical_effects VALUES(target,a.association_id,(change->>'observation')::uuid,(change->>'before')::bigint,(change->>'after')::bigint);
 END LOOP;
 PERFORM cms_private.verify_numerical_graph(snapshot,target);
 report:=cms_private.content_preflight(target);
 result:=cms_private.publish_content_draft(target,(report->>'revision')::integer,operation,report->>'validator',report->'heads');
 PERFORM cms_private.verify_numerical_graph(snapshot,target);
 IF cms_private.content_snapshot(source) IS DISTINCT FROM snapshot THEN RAISE EXCEPTION 'PRESERVATION: source graph changed'; END IF;
 DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;
 INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,target,p_catalog,result||jsonb_build_object('principal','maintenance'));
 RETURN target;
END $$;
REVOKE ALL ON FUNCTION public.publish_scenario_source_edition(jsonb) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.publish_scenario_source_edition(jsonb) TO service_role;

CREATE TABLE cms_private.provider_observations (
 request_id uuid PRIMARY KEY,provider text NOT NULL,observation jsonb NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE cms_private.provider_observations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON cms_private.provider_observations FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER provider_observations_immutable BEFORE UPDATE OR DELETE ON cms_private.provider_observations FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE FUNCTION public.record_provider_observation(p_request uuid,p_provider text,p_observation jsonb) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_maintenance();
 IF p_request IS NULL OR p_provider NOT IN ('census-acs','simulation-numerical-v1') OR jsonb_typeof(p_observation) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Invalid provider observation'; END IF;
 INSERT INTO cms_private.provider_observations(request_id,provider,observation) VALUES(p_request,p_provider,p_observation) ON CONFLICT DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM cms_private.provider_observations WHERE request_id=p_request AND provider=p_provider AND observation=p_observation) THEN RAISE EXCEPTION 'Provider request identity reused'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.record_provider_observation(uuid,text,jsonb) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.record_provider_observation(uuid,text,jsonb) TO service_role;

CREATE FUNCTION cms_private.invalidate_household_associations() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF (TG_TABLE_NAME='scenarios' AND to_jsonb(OLD)->'persona_intent' IS DISTINCT FROM to_jsonb(NEW)->'persona_intent')
 OR (TG_TABLE_NAME='personas' AND (to_jsonb(OLD)-ARRAY['name','persona_id','version_id']) IS DISTINCT FROM (to_jsonb(NEW)-ARRAY['name','persona_id','version_id'])) THEN
 UPDATE cms_private.numerical_associations a SET status='ambiguous',tax_copy_approved=false
 WHERE a.version_id=NEW.version_id AND (
 (a.table_name='choices' AND EXISTS(SELECT 1 FROM public.choices c JOIN public.scenarios s USING(scenario_id,version_id)
 WHERE c.choice_id=a.row_id AND (CASE WHEN TG_TABLE_NAME='scenarios' THEN s.scenario_id=(to_jsonb(NEW)->>'scenario_id')::uuid ELSE s.persona_intent=(to_jsonb(NEW)->>'persona_id')::uuid END)))
 OR (TG_TABLE_NAME='personas' AND a.table_name='persona_expenses' AND EXISTS(SELECT 1 FROM public.persona_expenses e WHERE e.expense_id=a.row_id AND e.persona_id=(to_jsonb(NEW)->>'persona_id')::uuid)));
 INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.invalidate_household_associations() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER cms_numerical_household_context AFTER UPDATE ON public.personas FOR EACH ROW EXECUTE FUNCTION cms_private.invalidate_household_associations();
CREATE TRIGGER cms_numerical_household_context AFTER UPDATE ON public.scenarios FOR EACH ROW EXECUTE FUNCTION cms_private.invalidate_household_associations();
-- New private authoring records participate in the existing protected cleanup.
DO $cleanup$
DECLARE d text;
BEGIN
 d:=pg_get_functiondef('public.cms_delete_draft(uuid,integer)'::regprocedure);
 d:=replace(d,'''cms_private.choice_order''::regclass]', '''cms_private.choice_order''::regclass,''cms_private.numerical_associations''::regclass,''cms_private.association_revisions''::regclass]');
 d:=replace(d,'FOREACH t IN ARRAY ARRAY[''cms_private.choice_order''','FOREACH t IN ARRAY ARRAY[''cms_private.numerical_associations'',''cms_private.association_revisions'',''cms_private.choice_order''');
 EXECUTE d;
END $cleanup$;

CREATE FUNCTION cms_private.mark_numerical_destination_missing() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE key text:=CASE TG_TABLE_NAME WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END;
BEGIN
 UPDATE cms_private.numerical_associations SET status='missing' WHERE version_id=OLD.version_id AND table_name=TG_TABLE_NAME AND row_id=(to_jsonb(OLD)->>key)::uuid;
 IF FOUND THEN INSERT INTO cms_private.association_revisions VALUES(OLD.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1; END IF;
 RETURN OLD;
END $$;
REVOKE ALL ON FUNCTION cms_private.mark_numerical_destination_missing() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER cms_numerical_missing AFTER DELETE ON public.jobs FOR EACH ROW EXECUTE FUNCTION cms_private.mark_numerical_destination_missing();
CREATE TRIGGER cms_numerical_missing AFTER DELETE ON public.choices FOR EACH ROW EXECUTE FUNCTION cms_private.mark_numerical_destination_missing();
CREATE TRIGGER cms_numerical_missing AFTER DELETE ON public.persona_expenses FOR EACH ROW EXECUTE FUNCTION cms_private.mark_numerical_destination_missing();
CREATE TRIGGER cms_numerical_missing AFTER DELETE ON public.scenario_edition_prices FOR EACH ROW EXECUTE FUNCTION cms_private.mark_numerical_destination_missing();

CREATE TABLE cms_private.association_events (
 event_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 version_id uuid NOT NULL,association_id uuid NOT NULL,
 actor uuid NOT NULL REFERENCES auth.users(id),before_state jsonb,after_state jsonb NOT NULL,
 recorded_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE cms_private.association_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON cms_private.association_events FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON SEQUENCE cms_private.association_events_event_id_seq FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER association_events_immutable BEFORE UPDATE OR DELETE ON cms_private.association_events FOR EACH ROW EXECUTE FUNCTION cms_private.immutable_publication();
CREATE FUNCTION cms_private.audit_numerical_association() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM cms_private.maintenance_capabilities WHERE version_id=NEW.version_id AND transaction_id=pg_current_xact_id()) THEN RETURN NEW; END IF;
 PERFORM cms_private.require_staff();
 IF TG_OP='INSERT' OR OLD IS DISTINCT FROM NEW THEN
 INSERT INTO cms_private.association_events(version_id,association_id,actor,before_state,after_state)
 VALUES(NEW.version_id,NEW.association_id,auth.uid(),CASE WHEN TG_OP='UPDATE' THEN to_jsonb(OLD) END,to_jsonb(NEW)); END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.audit_numerical_association() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER association_audit AFTER INSERT OR UPDATE ON cms_private.numerical_associations FOR EACH ROW EXECUTE FUNCTION cms_private.audit_numerical_association();
CREATE FUNCTION public.cms_numerical_associations(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN jsonb_build_object('version_id',p_version,'revision',coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_version),0),
 'associations',coalesce((SELECT jsonb_agg(to_jsonb(a) ORDER BY association_id) FROM cms_private.numerical_associations a WHERE version_id=p_version),'[]'));
END $$;
REVOKE ALL ON FUNCTION public.cms_numerical_associations(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_numerical_associations(uuid) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
