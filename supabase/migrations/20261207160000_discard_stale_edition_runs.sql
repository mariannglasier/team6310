BEGIN;

-- Match the eligibility for stale standalone runs in the retention job.
CREATE FUNCTION cms_private.is_stale_edition_run(run public.playthroughs)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT coalesce(run.session_id IS NULL AND run.status='active'
  AND run.last_gameplay_at < statement_timestamp()-interval '30 days'
  AND (run.owner_user_id IS NULL OR EXISTS(
   SELECT FROM auth.users u WHERE u.id=run.owner_user_id AND u.is_anonymous
  )),false)
$$;
REVOKE ALL ON FUNCTION cms_private.is_stale_edition_run(public.playthroughs)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE edit record; body text; fn regprocedure;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$LEFT JOIN public.playthroughs r ON r.version_id=p_source AND r.persona_id=p.persona_id$old$,
  $new$LEFT JOIN public.playthroughs r ON r.version_id=p_source AND r.persona_id=p.persona_id
    AND NOT cms_private.is_stale_edition_run(r)$new$),
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$JOIN persona_map m ON m.id=r.persona_id WHERE r.version_id=p_source AND m.successor IS NOT NULL$old$,
  $new$JOIN persona_map m ON m.id=r.persona_id WHERE r.version_id=p_source AND m.successor IS NOT NULL
    AND NOT cms_private.is_stale_edition_run(r)$new$),
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$'active_runs',(SELECT count(*) FROM public.playthroughs WHERE version_id=p_source AND (status IS NULL OR status NOT IN ('completed','ended'))),$old$,
  $new$'active_runs',(SELECT count(*) FROM public.playthroughs r WHERE r.version_id=p_source
    AND (r.status IS NULL OR r.status NOT IN ('completed','ended')) AND NOT cms_private.is_stale_edition_run(r)),
  'stale_runs',(SELECT count(*) FROM public.playthroughs r WHERE r.version_id=p_source AND cms_private.is_stale_edition_run(r)),$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$discarded integer:=0;$old$, $new$discarded integer:=0; stale_discarded integer:=0;$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$ SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk DEFERRED;

 IF p_target$old$,
  $new$ SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk DEFERRED;

 -- Remove stale runs before applying any persona-based successor maps.
 DELETE FROM popup_private.instances i USING public.playthroughs r
  WHERE i.playthrough_id=r.playthrough_id AND r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 DELETE FROM public.playthrough_expenses b USING public.playthroughs r
  WHERE b.playthrough_id=r.playthrough_id AND r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 DELETE FROM public.playthroughs r WHERE r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 GET DIAGNOSTICS stale_discarded=ROW_COUNT;

 IF p_target$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$'discarded',discarded);$old$, $new$'discarded',discarded+stale_discarded);$new$)
 ) AS patch(signature,anchor,replacement) LOOP
  fn:=edit.signature::regprocedure;
  body:=pg_get_functiondef(fn);
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Stale edition run migration needs review of %',fn;
  END IF;
  EXECUTE replace(body,edit.anchor,edit.replacement);
 END LOOP;
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
