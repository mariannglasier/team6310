BEGIN;
SET LOCAL lock_timeout = '5s';

-- CAC statistics are changed only through the CAC facts tab of a CMS draft. The shared registry
-- (public.cac_service_facts) is derived: only publication may write it, through
-- cms_private.mirror_cac_facts. Any other insert, update, delete or truncate is rejected so the
-- registry and the published editions cannot drift apart. Clients already hold no write grants;
-- this also stops direct edits from the dashboard, service role or SQL sessions.

CREATE FUNCTION cms_private.guard_cac_registry_write() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF current_setting('cac.registry_mirror', true) IS NOT DISTINCT FROM pg_current_xact_id()::text THEN
    RETURN COALESCE(NEW, OLD);
  END IF;
  RAISE EXCEPTION 'CAC statistics change only through the CAC facts tab of a CMS draft; publishing the edition updates the shared table.'
    USING ERRCODE = '42501';
END $$;
REVOKE ALL ON FUNCTION cms_private.guard_cac_registry_write() FROM PUBLIC, anon, authenticated, service_role;

DO $guard$
BEGIN
  IF to_regclass('public.cac_service_facts') IS NOT NULL THEN
    DROP TRIGGER IF EXISTS cac_registry_write_guard ON public.cac_service_facts;
    CREATE TRIGGER cac_registry_write_guard BEFORE INSERT OR UPDATE OR DELETE ON public.cac_service_facts
      FOR EACH ROW EXECUTE FUNCTION cms_private.guard_cac_registry_write();
    DROP TRIGGER IF EXISTS cac_registry_truncate_guard ON public.cac_service_facts;
    CREATE TRIGGER cac_registry_truncate_guard BEFORE TRUNCATE ON public.cac_service_facts
      FOR EACH STATEMENT EXECUTE FUNCTION cms_private.guard_cac_registry_write();
  END IF;
END $guard$;

-- Publication marks its own transaction as the one allowed to write the registry.
DO $patch$
DECLARE
  body text;
  needle constant text := E'  EXECUTE $q$\n    INSERT INTO public.cac_service_facts AS r';
  occurrences integer;
BEGIN
  body := pg_get_functiondef('cms_private.mirror_cac_facts(uuid,timestamptz)'::regprocedure);
  occurrences := (length(body) - length(replace(body, needle, ''))) / length(needle);
  IF occurrences <> 1 THEN
    RAISE EXCEPTION 'Definition drift in mirror_cac_facts: expected 1 occurrence, found %', occurrences;
  END IF;
  EXECUTE replace(body, needle, E'  PERFORM set_config(''cac.registry_mirror'', pg_current_xact_id()::text, true);\n' || needle);
END $patch$;

NOTIFY pgrst, 'reload schema';
COMMIT;
