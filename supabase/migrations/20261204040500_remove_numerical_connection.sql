BEGIN;

-- Extend the existing staff-only operation after its draft revision lock.
DO $migration$
DECLARE
  routine regprocedure:='public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)'::regprocedure;
  body text:=pg_get_functiondef(routine);
  anchor constant text:=$anchor$ IF p_action='pause' THEN$anchor$;
BEGIN
  IF strpos(body,anchor)=0 OR body LIKE '%association_revisions%' THEN
    RAISE EXCEPTION 'Unexpected numerical connection function definition';
  END IF;
  EXECUTE replace(body,anchor,$branch$ IF p_action='remove' THEN
   DELETE FROM cms_private.numerical_associations
   WHERE version_id=p_version AND association_id=existing.association_id
     AND table_name=p_table AND row_id=p_row AND column_name=p_column;
   IF NOT FOUND THEN RAISE EXCEPTION 'No saved connection to remove.'; END IF;
   UPDATE cms_private.workspaces SET revision=revision+1 WHERE version_id=p_version;
 ELSIF p_action='pause' THEN$branch$);
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
