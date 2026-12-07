BEGIN;

DO $review_counts$
DECLARE
 body text := pg_get_functiondef('cms_private.edition_delete_plan(uuid,uuid,jsonb)'::regprocedure);
 anchor text := $old$'groups',(SELECT count(*) FROM public.group_sessions WHERE version_id=p_source),$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Published deletion review counts require review';
 END IF;
 EXECUTE replace(body,anchor,$new$'individual_runs',(SELECT count(*) FROM public.playthroughs WHERE version_id=p_source AND session_id IS NULL),
  'groups',(SELECT count(*) FROM (
   SELECT session_id FROM public.group_sessions WHERE version_id=p_source
   UNION SELECT original_session_id FROM history
  ) sessions),$new$);
END $review_counts$;

NOTIFY pgrst,'reload schema';
COMMIT;
