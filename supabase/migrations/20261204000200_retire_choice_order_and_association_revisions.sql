BEGIN;

-- Choice order in the editor now follows the same ID ordering used in play.
-- Numerical v2 locks publication and checks the exact configuration fingerprint.
DO $migration$
DECLARE
 edit record;
 body text;
 signature text;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('public.cms_read_draft_choices(uuid)',
   $old$ORDER BY coalesce(o.position,0),c.choice_id$old$,$new$ORDER BY c.choice_id$new$),
 ('public.cms_read_draft_choices(uuid)',
   $old$LEFT JOIN cms_private.choice_order o USING(choice_id) $old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ INSERT INTO cms_private.choice_order VALUES(p_version,cid,pos) ON CONFLICT(choice_id) DO UPDATE SET position=excluded.position;$old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ pos:=pos+1;$old$,''),
 ('public.cms_save_scenario_bundle(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb)',
   $old$ pos integer:=0;$old$,''),
 ('cms_private.create_content_draft(uuid,text,uuid)',
   $old$ -- Preserve CMS-authored order when the published source is itself a CMS edition.
 INSERT INTO cms_private.choice_order(version_id,choice_id,position)
 SELECT v,l.draft_id,o.position FROM cms_private.choice_order o
 JOIN cms_private.lineage l ON l.version_id=v AND l.table_name='choices' AND l.source_id=o.choice_id
 WHERE o.version_id=p_source;$old$,''),
 ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
   $old$ IF EXISTS(
 (SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target)
 EXCEPT ALL SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target)
 UNION ALL
 (SELECT choice_id,position FROM cms_private.choice_order WHERE version_id=p_target EXCEPT ALL
 SELECT l.draft_id,o.position FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=p_target AND l.table_name='choices' AND l.source_id=o.choice_id WHERE o.version_id=(SELECT source_version FROM cms_private.workspaces WHERE version_id=p_target))) THEN RAISE EXCEPTION 'PRESERVATION: choice order mismatch'; END IF;$old$,''),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$ INSERT INTO cms_private.association_revisions VALUES(p_version,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1 RETURNING association_revisions.revision INTO revision;
 UPDATE cms_private.workspaces SET revision=workspaces.revision+1 WHERE version_id=p_version;$old$,
   $new$ UPDATE cms_private.workspaces SET revision=workspaces.revision+1 WHERE version_id=p_version
 RETURNING workspaces.revision INTO revision;$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$   UPDATE cms_private.association_revisions SET revision=revision+1 WHERE version_id=p_version;$old$,''),
 ('cms_private.track_numerical_override()',
   $old$ IF old_row IS DISTINCT FROM new_row THEN
 INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;
 END IF;$old$,''),
 ('cms_private.invalidate_household_associations()',
   $old$ INSERT INTO cms_private.association_revisions VALUES(NEW.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1;$old$,''),
 ('cms_private.copy_associations(uuid,uuid)',
   $old$ INSERT INTO cms_private.association_revisions VALUES(p_target,coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_source),0));$old$,''),
 ('cms_private.mark_numerical_destination_missing()',
   $old$ IF FOUND THEN INSERT INTO cms_private.association_revisions VALUES(OLD.version_id,1) ON CONFLICT(version_id) DO UPDATE SET revision=association_revisions.revision+1; END IF;$old$,''),
 ('public.numerical_refresh_state()',
   $old$ 'association_revision',coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=v),0),$old$,''),
 ('public.cms_numerical_associations(uuid)',
   $old$coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=p_version),0)$old$,
   $new$coalesce((SELECT revision FROM cms_private.workspaces WHERE version_id=p_version),0)$new$)
 ) AS changes(fn,old_text,new_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(edit.fn));
   IF body IS NULL OR length(body)-length(replace(body,edit.old_text,''))<>length(edit.old_text)
   THEN RAISE EXCEPTION 'Choice or numerical configuration contract drift: %',edit.fn; END IF;
   EXECUTE replace(body,edit.old_text,edit.new_text);
 END LOOP;

 FOREACH signature IN ARRAY ARRAY['public.cms_delete_draft(uuid,integer)',
   'public.cms_delete_scenario(uuid,integer,uuid,uuid)','cms_private.copy_content_graph(uuid,uuid,jsonb)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(signature));
   body:=replace(body,$token$'cms_private.choice_order'::regclass,$token$,'');
   body:=replace(body,$token$,'cms_private.choice_order'::regclass$token$,'');
   body:=replace(body,$token$'cms_private.choice_order',$token$,'');
   body:=replace(body,$token$,'cms_private.association_revisions'::regclass$token$,'');
   body:=replace(body,$token$'cms_private.association_revisions',$token$,'');
   body:=replace(body,$token$'choice_order',$token$,'');
   body:=replace(body,$token$'association_revisions',$token$,'');
   EXECUTE body;
 END LOOP;

 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND
     p.prosrc ~ 'cms_private\.(choice_order|association_revisions)\M'
 ) THEN RAISE EXCEPTION 'Legacy choice or association revision table still has live database callers'; END IF;
END $migration$;

DROP TABLE cms_private.choice_order;
DROP TABLE cms_private.association_revisions;

NOTIFY pgrst,'reload schema';
COMMIT;
