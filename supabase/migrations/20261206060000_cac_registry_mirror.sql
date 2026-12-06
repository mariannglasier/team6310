BEGIN;
SET LOCAL lock_timeout = '5s';

-- The shared CAC registry (public.cac_service_facts) mirrors the latest published
-- edition's CAC facts. Publishing an edition that holds CAC facts of its own copies any
-- new or changed value into the registry in the same transaction and stamps it with the
-- publication time and edition. The mirror is one-directional and never deletes. Editions
-- stay the source of truth; the registry is derived from them.

DO $columns$
BEGIN
  IF to_regclass('public.cac_service_facts') IS NOT NULL THEN
    -- No foreign key: content copy operations refuse unreviewed references to content_versions.
    ALTER TABLE public.cac_service_facts
      ADD COLUMN IF NOT EXISTS last_updated_at timestamptz,
      ADD COLUMN IF NOT EXISTS last_updated_version_id uuid;
    COMMENT ON COLUMN public.cac_service_facts.last_updated_at IS
      'Publication time of the edition that last changed this value; NULL for the original import.';
    COMMENT ON COLUMN public.cac_service_facts.last_updated_version_id IS
      'Edition whose publication last changed this value; NULL for the original import.';
  END IF;
END $columns$;

-- Baseline reads now carry the registry's last-updated time.
CREATE OR REPLACE FUNCTION cms_private.cac_facts(p_version uuid)
RETURNS TABLE(service_key text, fact_key text, fact_title text, reporting_year integer,
  value numeric, unit text, last_updated_at timestamptz, last_updated_by uuid, baseline boolean)
LANGUAGE plpgsql STABLE SET search_path = '' AS $$
BEGIN
  IF p_version IS NOT NULL AND EXISTS (SELECT 1 FROM public.cac_edition_facts e WHERE e.version_id = p_version) THEN
    RETURN QUERY SELECT e.service_key, e.fact_key, e.fact_title, e.reporting_year, e.value, e.unit,
      e.last_updated_at, e.last_updated_by, false
    FROM public.cac_edition_facts e WHERE e.version_id = p_version;
  ELSIF to_regclass('public.cac_service_facts') IS NOT NULL THEN
    RETURN QUERY EXECUTE 'SELECT f.service_key::text, f.fact_key::text, f.fact_title, f.reporting_year, f.value, f.unit, f.last_updated_at, NULL::uuid, true FROM public.cac_service_facts f';
  END IF;
END $$;

-- Copy new or changed edition values into the registry. Called only by publication.
CREATE FUNCTION cms_private.mirror_cac_facts(p_version uuid, p_published_at timestamptz) RETURNS integer
LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE changed integer := 0;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.content_versions
      WHERE version_id = p_version AND cms_managed AND status = 'published' AND published_at = p_published_at) THEN
    RAISE EXCEPTION 'CAC facts can be mirrored only from the edition being published';
  END IF;
  IF to_regclass('public.cac_service_facts') IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = p_version) THEN
    RETURN 0;
  END IF;
  EXECUTE $q$
    INSERT INTO public.cac_service_facts AS r
      (service_key, fact_key, fact_title, value, unit, reporting_year, last_updated_at, last_updated_version_id)
    SELECT e.service_key, e.fact_key, e.fact_title, e.value, e.unit, e.reporting_year, $2, $1
    FROM public.cac_edition_facts e WHERE e.version_id = $1
    ON CONFLICT (service_key, fact_key, reporting_year) DO UPDATE
      SET value = excluded.value,
          last_updated_at = excluded.last_updated_at,
          last_updated_version_id = excluded.last_updated_version_id
      WHERE r.value IS DISTINCT FROM excluded.value
  $q$ USING p_version, p_published_at;
  GET DIAGNOSTICS changed = ROW_COUNT;
  RETURN changed;
END $$;

DO $patch$
DECLARE
  edit record;
  body text;
  occurrences integer;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    -- Publication mirrors the edition's CAC facts right after the edition becomes published.
    ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
     $a$ UPDATE public.content_versions SET status='published',published_at=instant WHERE version_id=p_version;$a$,
     $b$ UPDATE public.content_versions SET status='published',published_at=instant WHERE version_id=p_version;
 PERFORM cms_private.mirror_cac_facts(p_version,instant);$b$),
    -- A draft's first CAC edit keeps the last-updated time the baseline already carries.
    ('public.cms_set_cac_facts(uuid,integer,uuid,integer,jsonb)',
     $a$    INSERT INTO public.cac_edition_facts (version_id, service_key, fact_key, fact_title, reporting_year, value, unit)
    SELECT p_version, c.service_key, c.fact_key, c.fact_title, c.reporting_year, c.value, c.unit
    FROM cms_private.cac_facts(p_version) c;$a$,
     $b$    INSERT INTO public.cac_edition_facts (version_id, service_key, fact_key, fact_title, reporting_year, value, unit, last_updated_at)
    SELECT p_version, c.service_key, c.fact_key, c.fact_title, c.reporting_year, c.value, c.unit, c.last_updated_at
    FROM cms_private.cac_facts(p_version) c;$b$)
  ) AS t(signature, needle, replacement) LOOP
    body := pg_get_functiondef(edit.signature::regprocedure);
    occurrences := (length(body) - length(replace(body, edit.needle, ''))) / length(edit.needle);
    IF occurrences <> 1 THEN
      RAISE EXCEPTION 'Definition drift in %: expected 1 occurrence, found %', edit.signature, occurrences;
    END IF;
    EXECUTE replace(body, edit.needle, edit.replacement);
  END LOOP;
END $patch$;

REVOKE ALL ON FUNCTION cms_private.mirror_cac_facts(uuid, timestamptz) FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION cms_private.cac_facts(uuid) FROM PUBLIC, anon, authenticated, service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
