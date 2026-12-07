BEGIN;
SELECT pg_advisory_xact_lock(6310,1115);

-- Published editions are immutable. Only the selector changes during activation.
CREATE TABLE cms_private.live_content_edition (
 singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
 version_id uuid NOT NULL,
 changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 changed_by uuid
);
REVOKE ALL ON cms_private.live_content_edition FROM PUBLIC, anon, authenticated, service_role;
INSERT INTO cms_private.live_content_edition(version_id)
SELECT version_id FROM public.content_versions
WHERE status='published' AND published_at IS NOT NULL
ORDER BY version_number DESC LIMIT 1;

CREATE FUNCTION public.get_live_content_version() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT version_id FROM cms_private.live_content_edition
$$;
REVOKE ALL ON FUNCTION public.get_live_content_version() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_live_content_version() TO anon, authenticated, service_role;

CREATE FUNCTION cms_private.activate_content_version(p_version uuid,p_actor uuid)
RETURNS uuid LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(6310,1115);
 IF NOT EXISTS(SELECT FROM public.content_versions WHERE version_id=p_version
   AND status='published' AND published_at IS NOT NULL) THEN
   RAISE EXCEPTION 'Choose a published edition.' USING ERRCODE='22023';
 END IF;
 INSERT INTO cms_private.live_content_edition AS live(version_id,changed_by)
 VALUES(p_version,p_actor)
 ON CONFLICT(singleton) DO UPDATE SET
   version_id=excluded.version_id,changed_by=excluded.changed_by,changed_at=clock_timestamp()
 WHERE live.version_id IS DISTINCT FROM excluded.version_id;
 RETURN p_version;
END $$;
REVOKE ALL ON FUNCTION cms_private.activate_content_version(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION public.cms_set_live_content_version(p_version uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN cms_private.activate_content_version(p_version,auth.uid());
END $$;
REVOKE ALL ON FUNCTION public.cms_set_live_content_version(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_set_live_content_version(uuid) TO authenticated;

-- Preserve the review payload shape and record both inputs that affect review.
CREATE OR REPLACE FUNCTION cms_private.publication_heads() RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT jsonb_build_object('individual',live.id,'group',live.id,'newest',
   (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL
    ORDER BY version_number DESC LIMIT 1))
 FROM (SELECT public.get_live_content_version() id) live
$$;

CREATE OR REPLACE FUNCTION public.cms_list_publications() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN coalesce((SELECT jsonb_agg(coalesce(p.result,'{}'::jsonb)||jsonb_build_object(
   'version_id',v.version_id,'version_number',v.version_number,'published_at',v.published_at,
   'name',coalesce(w.name,'Edition '||v.version_number),'source_version',w.source_version,
   'is_live',v.version_id IS NOT DISTINCT FROM public.get_live_content_version()
 ) ORDER BY v.version_number DESC)
 FROM public.content_versions v
 LEFT JOIN cms_private.workspaces w USING(version_id)
 LEFT JOIN cms_private.publications p USING(version_id)
 WHERE v.status='published' AND v.published_at IS NOT NULL),'[]');
END $$;

DO $migration$
DECLARE edit record; body text; original_hash text; fn regprocedure;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('public.start_individual_playthrough(uuid)',
  $a$WHERE p.persona_id=p_persona_id AND v.status='published'$a$,
  $b$WHERE p.persona_id=p_persona_id AND v.version_id=public.get_live_content_version() AND v.status='published'$b$),
 ('group_private.configure_host_session(boolean,integer)',
  $a$where status = 'published' and published_at is not null$a$,
  $b$where version_id = public.get_live_content_version() and status = 'published' and published_at is not null$b$),
 ('cms_private.publication_rule(text)',
  $a$'PUB-ORDER','blocker','Draft number is not strictly greater than the highest published number, or final server timestamp would leave either default selector pointing elsewhere. No renumbering or selector workaround.'$a$,
  $b$'PUB-ORDER','warning','A higher-numbered edition is already published. Publishing this draft leaves the shared CAC baseline unchanged.'$b$),
 ('cms_private.content_preflight(uuid)',
  $a$AND version_number>=v.version_number)
 OR EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at>clock_timestamp()) THEN$a$,
  $b$AND version_number>v.version_number) THEN$b$),
 ('cms_private.content_preflight(uuid)',
  $a$The edition has been overtaken, or a future publication timestamp prevents a shared default. Create a fresh draft from the latest canonical published edition.$a$,
  $b$A higher-numbered edition is already published. You can publish this draft, and the shared CAC baseline will stay as it is.$b$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $a$ PERFORM cms_private.mirror_cac_facts(p_version,instant);$a$,
  $b$ IF w.maintenance THEN
   PERFORM cms_private.activate_content_version(p_version,NULL);
 ELSIF NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;$b$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $a$ IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',p_version,'group',p_version) THEN
  RAISE EXCEPTION 'PUB-ORDER: selectors would not agree on the new canonical edition'; END IF;$a$,
  $b$$b$),
 ('public.publish_scenario_source_edition(jsonb)',
  $a$IF heads IS DISTINCT FROM jsonb_build_object('individual',source,'group',source)$a$,
  $b$IF (heads->>'individual')::uuid IS DISTINCT FROM source$b$),
 ('public.cms_read_draft_core(uuid)',
  $a$ SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version;
 RETURN jsonb_build_object('workspace',to_jsonb(w),$a$,
  $b$ SELECT * INTO w FROM cms_private.workspaces WHERE version_id=p_version;
 IF NOT FOUND THEN
  SELECT version_id,version_id,'Edition '||version_number,0,published_at
    INTO STRICT w.version_id,w.source_version,w.name,w.revision,w.updated_at
  FROM public.content_versions WHERE version_id=p_version AND status='published' AND published_at IS NOT NULL;
 END IF;
 RETURN jsonb_build_object('workspace',to_jsonb(w),$b$)
 ) AS changes(signature,anchor,replacement) LOOP
  fn:=edit.signature::regprocedure;
  body:=pg_get_functiondef(fn);
  original_hash:=md5(body);
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Live edition migration needs review of % (anchor %)',fn,edit.anchor;
  END IF;
  EXECUTE replace(body,edit.anchor,edit.replacement);
  UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(fn))
   WHERE to_regprocedure(signature)=fn AND definition_hash=original_hash;
 END LOOP;
END $migration$;

DO $recovery$
DECLARE
 fn regprocedure := 'public.cms_recover_draft(uuid,integer,uuid,text,uuid)'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := $old$ IF p_source IS NULL OR p_source::text IS DISTINCT FROM cms_private.publication_heads()->>'individual' THEN
  RAISE EXCEPTION 'Latest canonical published source changed. Review recovery again.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions d JOIN public.content_versions latest ON latest.version_id=p_source WHERE d.version_id=p_version AND d.version_number<=latest.version_number) THEN
  RAISE EXCEPTION 'This draft is not overtaken. Create a normal new draft if needed.'; END IF;$old$;
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Live edition recovery definition requires review'; END IF;
 EXECUTE replace(body,anchor,$new$ IF NOT EXISTS(SELECT FROM public.content_versions
  WHERE version_id=p_source AND status='published' AND published_at IS NOT NULL) THEN
  RAISE EXCEPTION 'Choose a published edition.' USING ERRCODE='22023'; END IF;$new$);
END $recovery$;

NOTIFY pgrst,'reload schema';
COMMIT;
