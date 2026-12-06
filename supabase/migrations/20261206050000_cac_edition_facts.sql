BEGIN;
SET LOCAL lock_timeout = '5s';

-- CAC statistics become edition content. Staff edit them inside a CMS draft;
-- publishing freezes them with the edition. The shared annual registry
-- (public.cac_services / public.cac_service_facts) is the unchanged baseline:
-- an edition with no rows of its own reads the registry, and nothing in a
-- published edition is backfilled or altered.
CREATE TABLE public.cac_edition_facts (
  version_id uuid NOT NULL REFERENCES public.content_versions(version_id) ON DELETE CASCADE,
  service_key text NOT NULL CHECK (service_key ~ '^[a-z][a-z0-9_]{1,99}$'),
  fact_key text NOT NULL CHECK (fact_key ~ '^[a-z][a-z0-9_]{1,99}$'),
  fact_title text NOT NULL CHECK (length(btrim(fact_title)) > 0),
  reporting_year integer NOT NULL CHECK (reporting_year BETWEEN 1900 AND 2199),
  value numeric NOT NULL CHECK (value >= 0 AND value < 1000000000000),
  unit text NOT NULL CHECK (length(btrim(unit)) > 0),
  last_updated_at timestamptz,
  last_updated_by uuid,
  PRIMARY KEY (version_id, service_key, fact_key, reporting_year)
);
CREATE INDEX cac_edition_facts_family ON public.cac_edition_facts (version_id, service_key, fact_key, reporting_year DESC);

ALTER TABLE public.cac_edition_facts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cac_edition_facts FROM PUBLIC, anon, authenticated;
CREATE TRIGGER cms_content_guard BEFORE INSERT OR UPDATE OR DELETE ON public.cac_edition_facts
  FOR EACH ROW EXECUTE FUNCTION cms_private.content_guard();

-- The facts one edition sees: its own rows when it has any, otherwise the shared baseline.
CREATE FUNCTION cms_private.cac_facts(p_version uuid)
RETURNS TABLE(service_key text, fact_key text, fact_title text, reporting_year integer,
  value numeric, unit text, last_updated_at timestamptz, last_updated_by uuid, baseline boolean)
LANGUAGE plpgsql STABLE SET search_path = '' AS $$
BEGIN
  IF p_version IS NOT NULL AND EXISTS (SELECT 1 FROM public.cac_edition_facts e WHERE e.version_id = p_version) THEN
    RETURN QUERY SELECT e.service_key, e.fact_key, e.fact_title, e.reporting_year, e.value, e.unit,
      e.last_updated_at, e.last_updated_by, false
    FROM public.cac_edition_facts e WHERE e.version_id = p_version;
  ELSIF to_regclass('public.cac_service_facts') IS NOT NULL THEN
    RETURN QUERY EXECUTE 'SELECT f.service_key::text, f.fact_key::text, f.fact_title, f.reporting_year, f.value, f.unit, NULL::timestamptz, NULL::uuid, true FROM public.cac_service_facts f';
  END IF;
END $$;

-- Readable player-facing text for a CAC figure: $796,416.64, 1,160,328 pounds, 610.
CREATE FUNCTION cms_private.cac_display_value(p_value numeric, p_unit text) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT CASE p_unit
    WHEN 'Dollars' THEN '$' || trim(to_char(round(p_value, 2),
      CASE WHEN round(p_value, 2) = trunc(p_value) THEN 'FM999,999,999,999,990' ELSE 'FM999,999,999,999,990.00' END))
    WHEN 'Pounds' THEN trim(to_char(round(p_value), 'FM999,999,999,999,990')) || ' pounds'
    WHEN 'Number' THEN trim(to_char(round(p_value), 'FM999,999,999,999,990'))
    ELSE p_value::text || ' ' || p_unit
  END
$$;

-- Fact families that a scenario fact can connect to, with the latest year the draft holds.
CREATE FUNCTION public.cms_cac_fact_options(p_version uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM cms_private.require_staff();
  RETURN coalesce((
    SELECT jsonb_agg(jsonb_build_object('service_key', s.service_key, 'fact_key', s.fact_key,
      'title', s.fact_title, 'year', s.reporting_year) ORDER BY s.fact_title, s.service_key, s.fact_key)
    FROM (SELECT DISTINCT ON (c.service_key, c.fact_key) c.service_key, c.fact_key, c.fact_title, c.reporting_year
      FROM cms_private.cac_facts(p_version) c
      ORDER BY c.service_key, c.fact_key, c.reporting_year DESC) s
  ), '[]'::jsonb);
END $$;

-- Staff write: set values for one reporting year, any subset of the existing facts.
-- Atomic; a single invalid entry rolls everything back. Draft-only, staff-only.
CREATE FUNCTION public.cms_set_cac_facts(
  p_version uuid, p_revision integer, p_request uuid, p_year integer, p_entries jsonb
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  w cms_private.workspaces;
  entry jsonb;
  family record;
  current_row record;
  changes jsonb[] := '{}';
  seen text[] := '{}';
  ident text;
  added integer := 0;
  updated integer := 0;
  was_insert boolean;
  stamp timestamptz := clock_timestamp();
BEGIN
  PERFORM cms_private.require_staff();
  SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id = p_version FOR UPDATE;
  IF NOT EXISTS (SELECT 1 FROM public.content_versions
    WHERE version_id = p_version AND cms_managed AND status = 'draft' AND published_at IS NULL) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  IF p_request IS NULL THEN RAISE EXCEPTION 'Request ID required'; END IF;
  IF w.revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE = '40001';
  END IF;
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND extract(year FROM now())::integer + 1 THEN
    RAISE EXCEPTION 'Enter a reporting year from 2000 to %.', extract(year FROM now())::integer + 1;
  END IF;
  IF jsonb_typeof(p_entries) IS DISTINCT FROM 'array' OR jsonb_array_length(p_entries) NOT BETWEEN 1 AND 500 THEN
    RAISE EXCEPTION 'Enter between 1 and 500 CAC facts.';
  END IF;

  FOR entry IN SELECT value FROM jsonb_array_elements(p_entries) LOOP
    IF jsonb_typeof(entry) IS DISTINCT FROM 'object'
       OR entry - ARRAY['service_key', 'fact_key', 'value'] <> '{}'
       OR NOT (entry ? 'service_key' AND entry ? 'fact_key' AND entry ? 'value')
       OR jsonb_typeof(entry -> 'service_key') IS DISTINCT FROM 'string'
       OR jsonb_typeof(entry -> 'fact_key') IS DISTINCT FROM 'string'
       OR jsonb_typeof(entry -> 'value') NOT IN ('number', 'string')
    THEN RAISE EXCEPTION 'Each CAC fact needs a service, a fact and a value.'; END IF;
    IF (entry ->> 'value') !~ '^[0-9]{1,12}(\.[0-9]{1,6})?$' THEN
      RAISE EXCEPTION 'CAC values must be non-negative numbers with at most six decimal places.';
    END IF;
    ident := (entry ->> 'service_key') || '/' || (entry ->> 'fact_key');
    IF ident = ANY (seen) THEN RAISE EXCEPTION 'Each CAC fact can be entered only once.'; END IF;
    seen := seen || ident;
    SELECT c.fact_title, c.unit INTO family
    FROM cms_private.cac_facts(p_version) c
    WHERE c.service_key = entry ->> 'service_key' AND c.fact_key = entry ->> 'fact_key'
    ORDER BY c.reporting_year DESC LIMIT 1;
    IF NOT FOUND THEN RAISE EXCEPTION 'Unknown CAC fact %.', ident; END IF;
    SELECT c.value INTO current_row FROM cms_private.cac_facts(p_version) c
    WHERE c.service_key = entry ->> 'service_key' AND c.fact_key = entry ->> 'fact_key'
      AND c.reporting_year = p_year;
    IF NOT FOUND OR current_row.value <> (entry ->> 'value')::numeric THEN
      changes := changes || entry;
    END IF;
  END LOOP;

  IF cardinality(changes) = 0 THEN
    RETURN jsonb_build_object('changed', 0, 'added', 0, 'updated', 0, 'revision', w.revision);
  END IF;

  -- The first CAC edit stores this draft's complete set (baseline or inherited values).
  IF NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = p_version) THEN
    INSERT INTO public.cac_edition_facts (version_id, service_key, fact_key, fact_title, reporting_year, value, unit)
    SELECT p_version, c.service_key, c.fact_key, c.fact_title, c.reporting_year, c.value, c.unit
    FROM cms_private.cac_facts(p_version) c;
  END IF;

  FOREACH entry IN ARRAY changes LOOP
    SELECT c.fact_title, c.unit INTO family
    FROM cms_private.cac_facts(p_version) c
    WHERE c.service_key = entry ->> 'service_key' AND c.fact_key = entry ->> 'fact_key'
    ORDER BY c.reporting_year DESC LIMIT 1;
    INSERT INTO public.cac_edition_facts AS e
      (version_id, service_key, fact_key, fact_title, reporting_year, value, unit, last_updated_at, last_updated_by)
    VALUES (p_version, entry ->> 'service_key', entry ->> 'fact_key', family.fact_title, p_year,
      (entry ->> 'value')::numeric, family.unit, stamp, auth.uid())
    ON CONFLICT (version_id, service_key, fact_key, reporting_year) DO UPDATE
      SET value = excluded.value, last_updated_at = excluded.last_updated_at,
          last_updated_by = excluded.last_updated_by
    RETURNING (xmax = 0) INTO was_insert;
    IF was_insert THEN added := added + 1; ELSE updated := updated + 1; END IF;
  END LOOP;

  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now()
  WHERE version_id = p_version RETURNING revision INTO w.revision;
  RETURN jsonb_build_object('changed', added + updated, 'added', added, 'updated', updated, 'revision', w.revision);
END $$;

-- Draft reads return the CAC facts this edition sees and whether they are still the shared baseline.
ALTER FUNCTION public.cms_read_draft(uuid) RENAME TO cms_read_draft_before_cac_facts;
REVOKE ALL ON FUNCTION public.cms_read_draft_before_cac_facts(uuid) FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.cms_read_draft(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE base jsonb; facts jsonb; services jsonb := '[]'::jsonb;
BEGIN
  base := public.cms_read_draft_before_cac_facts(p_version);
  SELECT coalesce(jsonb_agg(jsonb_build_object('service_key', c.service_key, 'fact_key', c.fact_key,
    'fact_title', c.fact_title, 'reporting_year', c.reporting_year, 'value', c.value, 'unit', c.unit,
    'last_updated_at', c.last_updated_at) ORDER BY c.service_key, c.fact_key, c.reporting_year), '[]'::jsonb)
  INTO facts FROM cms_private.cac_facts(p_version) c;
  IF to_regclass('public.cac_services') IS NOT NULL THEN
    EXECUTE 'SELECT coalesce(jsonb_agg(jsonb_build_object(''service_key'', service_key, ''service_name'', service_name) ORDER BY service_name), ''[]''::jsonb) FROM public.cac_services' INTO services;
  END IF;
  RETURN base || jsonb_build_object(
    'cac_facts', facts,
    'cac_services', services,
    'cac_facts_baseline', NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = p_version)
  );
END $$;

-- Fact connections: a CAC source may name the fact itself (service_key + fact_key) and then
-- resolves to the latest year the edition holds. Existing {kind:cac,id} sources stay pinned.
DO $patch$
DECLARE
  edit record;
  body text;
  occurrences integer;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    -- Register the edition table with every operation that copies, verifies or removes edition content.
    ('cms_private.create_content_draft(uuid,text,uuid)',
     $a$'scenario_edition_prices','popup_events']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts']$b$, 1),
    ('cms_private.content_snapshot(uuid)',
     $a$'scenario_edition_prices','popup_events']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts']$b$, 1),
    ('cms_private.copy_content_graph(uuid,uuid,jsonb)',
     $a$'scenario_edition_prices','popup_events']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts']$b$, 1),
    ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
     $a$'scenario_edition_prices','popup_events']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts']$b$, 1),
    ('cms_private.content_preflight(uuid)',
     $a$'scenario_edition_prices','popup_events']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts']$b$, 1),
    ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
     $a$'public.popup_events'::regclass]$a$, $b$'public.popup_events'::regclass,'public.cac_edition_facts'::regclass]$b$, 1),
    ('public.cms_delete_draft(uuid,integer)',
     $a$'public.popup_events'::regclass,'cms_private.numerical_associations'::regclass]$a$,
     $b$'public.popup_events'::regclass,'public.cac_edition_facts'::regclass,'cms_private.numerical_associations'::regclass]$b$, 1),
    ('public.cms_delete_draft(uuid,integer)',
     $a$FOREACH t IN ARRAY ARRAY['public.popup_events',$a$, $b$FOREACH t IN ARRAY ARRAY['public.cac_edition_facts','public.popup_events',$b$, 1),
    -- Resolve connected facts against the edition being published, previewed or verified.
    ('cms_private.apply_fact_templates(uuid,boolean)',
     $a$cms_private.resolve_fact_template(fact.fact_source,fact.text_template)$a$,
     $b$cms_private.resolve_fact_template(fact.fact_source,fact.text_template,p_version)$b$, 1),
    ('cms_private.content_preflight(uuid)',
     $a$cms_private.resolve_fact_template(x.fact_source,x.text_template)$a$,
     $b$cms_private.resolve_fact_template(x.fact_source,x.text_template,p_version)$b$, 2),
    ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
     $a$cms_private.resolve_fact_template(item->'fact_source',item->>'text_template')$a$,
     $b$cms_private.resolve_fact_template(item->'fact_source',item->>'text_template',p_target)$b$, 1),
    ('cms_private.fact_tokens(jsonb)',
     $a$   IF p_source-ARRAY['kind','id']<>'{}' OR coalesce(p_source->>'id','') !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN RAISE EXCEPTION 'Choose a CAC service fact'; END IF;
   RETURN ARRAY['value','unit','period'];$a$,
     $b$   IF p_source ? 'id' THEN
     IF p_source-ARRAY['kind','id']<>'{}' OR coalesce(p_source->>'id','') !~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' THEN RAISE EXCEPTION 'Choose a CAC service fact'; END IF;
   ELSIF p_source-ARRAY['kind','service_key','fact_key']<>'{}'
       OR jsonb_typeof(p_source->'service_key') IS DISTINCT FROM 'string'
       OR jsonb_typeof(p_source->'fact_key') IS DISTINCT FROM 'string'
       OR p_source->>'service_key' !~ '^[a-z][a-z0-9_]{1,99}$'
       OR p_source->>'fact_key' !~ '^[a-z][a-z0-9_]{1,99}$'
   THEN RAISE EXCEPTION 'Choose a CAC service fact'; END IF;
   RETURN ARRAY['value','unit','period','display_value'];$b$, 1)
  ) AS edits(signature, old_text, new_text, expected)
  LOOP
    body := pg_get_functiondef(to_regprocedure(edit.signature));
    IF body IS NULL THEN RAISE EXCEPTION 'CAC facts integration: % is missing', edit.signature; END IF;
    occurrences := (length(body) - length(replace(body, edit.old_text, ''))) / length(edit.old_text);
    IF occurrences <> edit.expected THEN
      RAISE EXCEPTION 'CAC facts integration requires review of % (expected % match(es), found %)',
        edit.signature, edit.expected, occurrences;
    END IF;
    EXECUTE replace(body, edit.old_text, edit.new_text);
  END LOOP;
END $patch$;

-- The resolver gains an edition argument. Build it from the installed two-argument definition,
-- then turn the two-argument form into a baseline-only wrapper so there is one implementation.
DO $resolver$
DECLARE
  body text := pg_get_functiondef('cms_private.resolve_fact_template(jsonb,text)'::regprocedure);
  edit record;
  occurrences integer;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    ($a$CREATE OR REPLACE FUNCTION cms_private.resolve_fact_template(p_source jsonb, p_template text)$a$,
     $b$CREATE OR REPLACE FUNCTION cms_private.resolve_fact_template(p_source jsonb, p_template text, p_version uuid)$b$),
    ($a$   IF to_regclass('public.cac_service_facts') IS NULL THEN RETURN NULL; END IF;
   EXECUTE 'SELECT to_jsonb(f) FROM public.cac_service_facts f WHERE fact_id=$1'
      INTO service_fact USING (p_source->>'id')::uuid;$a$,
     $b$   IF p_source ? 'id' THEN
     IF to_regclass('public.cac_service_facts') IS NULL THEN RETURN NULL; END IF;
     EXECUTE 'SELECT to_jsonb(f) FROM public.cac_service_facts f WHERE fact_id=$1'
        INTO service_fact USING (p_source->>'id')::uuid;
   ELSE
     SELECT jsonb_build_object('service_key',c.service_key,'fact_key',c.fact_key,'fact_title',c.fact_title,
       'reporting_year',c.reporting_year,'value',c.value,'unit',c.unit,'last_updated_at',c.last_updated_at)
     INTO service_fact
     FROM cms_private.cac_facts(p_version) c
     WHERE c.service_key=p_source->>'service_key' AND c.fact_key=p_source->>'fact_key'
     ORDER BY c.reporting_year DESC LIMIT 1;
   END IF;$b$),
    ($a$tokens:=jsonb_build_object('value',service_fact->>'value','unit',service_fact->>'unit');$a$,
     $b$tokens:=jsonb_build_object('value',service_fact->>'value','unit',service_fact->>'unit',
      'display_value',cms_private.cac_display_value((service_fact->>'value')::numeric,service_fact->>'unit'));$b$)
  ) AS edits(old_text, new_text)
  LOOP
    occurrences := (length(body) - length(replace(body, edit.old_text, ''))) / length(edit.old_text);
    IF occurrences <> 1 THEN
      RAISE EXCEPTION 'CAC facts integration requires review of cms_private.resolve_fact_template';
    END IF;
    body := replace(body, edit.old_text, edit.new_text);
  END LOOP;
  EXECUTE body;
END $resolver$;

CREATE OR REPLACE FUNCTION cms_private.resolve_fact_template(p_source jsonb, p_template text)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path = '' AS $$
BEGIN
  RETURN cms_private.resolve_fact_template(p_source, p_template, NULL::uuid);
END $$;

CREATE FUNCTION public.cms_preview_fact_template(p_source jsonb, p_template text, p_version uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM cms_private.require_staff();
  RETURN cms_private.resolve_fact_template(p_source, p_template, p_version);
END $$;

REVOKE ALL ON FUNCTION
  cms_private.cac_facts(uuid),
  cms_private.cac_display_value(numeric, text),
  cms_private.resolve_fact_template(jsonb, text, uuid),
  public.cms_cac_fact_options(uuid),
  public.cms_set_cac_facts(uuid, integer, uuid, integer, jsonb),
  public.cms_read_draft(uuid),
  public.cms_preview_fact_template(jsonb, text, uuid)
FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION
  public.cms_cac_fact_options(uuid),
  public.cms_set_cac_facts(uuid, integer, uuid, integer, jsonb),
  public.cms_read_draft(uuid),
  public.cms_preview_fact_template(jsonb, text, uuid)
TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
