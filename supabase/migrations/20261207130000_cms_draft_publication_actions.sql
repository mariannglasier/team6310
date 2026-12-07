BEGIN;
SELECT pg_advisory_xact_lock(6310,1115);

ALTER TABLE cms_private.workspaces ALTER COLUMN source_version DROP NOT NULL;

CREATE OR REPLACE FUNCTION public.cms_create_draft(p_source uuid,p_name text,p_request uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v uuid; prior cms_private.workspaces;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_request IS NULL OR p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 1 AND 120 THEN
  RAISE EXCEPTION 'Draft name and request required';
 END IF;
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO prior FROM cms_private.workspaces WHERE created_by=auth.uid() AND request_id=p_request;
 IF FOUND THEN
  IF prior.source_version IS DISTINCT FROM p_source OR prior.name IS DISTINCT FROM btrim(p_name) THEN
   RAISE EXCEPTION 'Request reused with different input';
  END IF;
  RETURN prior.version_id;
 END IF;
 IF p_source IS NOT NULL THEN
  RETURN cms_private.create_content_draft(p_source,p_name,p_request);
 END IF;

 INSERT INTO public.content_versions(version_id,version_number,status,created_by,created_at,published_at,change_summary,cms_managed)
 VALUES(gen_random_uuid(),1,'draft',auth.uid(),now(),NULL,btrim(p_name),true) RETURNING version_id INTO v;
 INSERT INTO cms_private.workspaces(version_id,source_version,name,created_by,request_id)
 VALUES(v,NULL,btrim(p_name),auth.uid(),p_request);
 INSERT INTO public.cac_edition_facts
  (version_id,service_key,fact_key,fact_title,reporting_year,value,unit,last_updated_at)
 SELECT v,c.service_key,c.fact_key,c.fact_title,c.reporting_year,c.value,c.unit,c.last_updated_at
 FROM cms_private.cac_facts(NULL) c;
 RETURN v;
END $$;

-- Extend publication without changing the maintenance or legacy caller signatures.
DO $migration$
DECLARE
 fn regprocedure := 'cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)'::regprocedure;
 body text := pg_get_functiondef(fn);
 edit record;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
  ($a$p_heads jsonb)$a$, $b$p_heads jsonb, p_set_live boolean)$b$),
  ($a$jsonb_build_array('publish',p_version,p_revision,p_validator,p_heads);$a$,
   $b$jsonb_build_array('publish',p_version,p_revision,p_validator,p_heads)
        || CASE WHEN p_set_live THEN '[true]'::jsonb ELSE '[]'::jsonb END;$b$),
  ($a$ IF w.maintenance THEN
   PERFORM cms_private.activate_content_version(p_version,NULL);
 ELSIF NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;$a$,
   $b$ IF NOT w.maintenance AND NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;
 IF w.maintenance OR p_set_live THEN
   PERFORM cms_private.activate_content_version(p_version,auth.uid());
 END IF;$b$)
 ) AS patch(anchor,replacement) LOOP
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Publication actions migration needs review of %',edit.anchor;
  END IF;
  body:=replace(body,edit.anchor,edit.replacement);
 END LOOP;
 EXECUTE body;
END $migration$;

REVOKE ALL ON FUNCTION cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb,boolean)
 FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION cms_private.publish_content_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb)
RETURNS jsonb LANGUAGE sql SET search_path='' AS $$
 SELECT cms_private.publish_content_draft(p_version,p_revision,p_request,p_validator,p_heads,false)
$$;

CREATE FUNCTION public.cms_publish_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb,p_set_live boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN cms_private.publish_content_draft(p_version,p_revision,p_request,p_validator,p_heads,p_set_live);
END $$;
REVOKE ALL ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb,boolean)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb,boolean) TO authenticated;

DO $migration$
DECLARE
 fn regprocedure := 'public.cms_list_publications()'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := '''name'',coalesce(w.name,''Edition ''||v.version_number),''source_version'',w.source_version,';
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Published list definition requires review'; END IF;
 EXECUTE replace(body,anchor,anchor||' ''revision'',coalesce(w.revision,0),');
END $migration$;

DO $empty_review$
DECLARE
 body text := pg_get_functiondef('cms_private.content_preflight(uuid)'::regprocedure);
 anchor text := 'IF w.source_version::text IS DISTINCT FROM heads->>''individual'' THEN';
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Publication source comparison requires review'; END IF;
 EXECUTE replace(body,anchor,replace(anchor,'IF ','IF w.source_version IS NOT NULL AND '));
END $empty_review$;

NOTIFY pgrst,'reload schema';
COMMIT;
