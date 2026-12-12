BEGIN;

DO $migration$
DECLARE
  guard regprocedure := to_regprocedure('public.guard_scenario_edition_prices()');
  body text;
  anchor constant text := E'BEGIN\n IF TG_OP<>''INSERT''';
BEGIN
  -- Some local snapshots only have the shared CMS content guard.
  IF guard IS NULL THEN
    RETURN;
  END IF;

  body := replace(pg_get_functiondef(guard), E'\r\n', E'\n');
  IF length(body) - length(replace(body, anchor, '')) <> length(anchor) THEN
    RAISE EXCEPTION 'Unexpected scenario edition price guard definition';
  END IF;

  EXECUTE replace(body, anchor, $guard$BEGIN
 IF TG_OP = 'DELETE' THEN
   IF cms_private.edition_delete_permitted(OLD.version_id) THEN
     RETURN OLD;
   END IF;
 END IF;
 IF TG_OP<>'INSERT'$guard$);
  -- Call the private permit check without granting it to table writers.
  ALTER FUNCTION public.guard_scenario_edition_prices() SECURITY DEFINER;
END $migration$;

COMMIT;
