BEGIN;

CREATE FUNCTION cms_private.discard_individual_run_on_edition_deletion(run public.playthroughs)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT coalesce(run.session_id IS NULL AND run.status='active',false)
$$;
REVOKE ALL ON FUNCTION cms_private.discard_individual_run_on_edition_deletion(public.playthroughs)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE fn regprocedure; body text;
BEGIN
 FOREACH fn IN ARRAY ARRAY[
  'cms_private.edition_delete_plan(uuid,uuid,jsonb)'::regprocedure,
  'public.cms_delete_published_edition(uuid,uuid,jsonb,text)'::regprocedure
 ] LOOP
  body:=pg_get_functiondef(fn);
  IF strpos(body,'cms_private.is_stale_edition_run(r)')=0 THEN
   RAISE EXCEPTION 'Edition individual run selection requires review: %',fn;
  END IF;
  body:=replace(body,'cms_private.is_stale_edition_run(r)',
    'cms_private.discard_individual_run_on_edition_deletion(r)');
  body:=replace(body,'''stale_runs''','''active_individual_runs_to_discard''');
  body:=replace(body,'stale_discarded','active_individual_discarded');
  EXECUTE replace(body,'Remove stale runs before applying','Remove active standalone runs before applying');
 END LOOP;
END $migration$;

DROP FUNCTION cms_private.is_stale_edition_run(public.playthroughs);
NOTIFY pgrst,'reload schema';
COMMIT;
