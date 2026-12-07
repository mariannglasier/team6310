BEGIN;

DO $migration$
DECLARE
 body text := pg_get_functiondef('cms_private.version_guard()'::regprocedure);
 anchor text := $old$(SELECT coalesce(max(version_number),0) FROM public.content_versions))+1
   RETURNING last_number INTO NEW.version_number;$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Edition number counter definition requires review';
 END IF;
 EXECUTE replace(body,anchor,$new$(SELECT coalesce(max(version_number),0) FROM public.content_versions))+1
   WHERE singleton
   RETURNING last_number INTO NEW.version_number;$new$);
END $migration$;

COMMIT;
