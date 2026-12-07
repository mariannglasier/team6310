BEGIN;

ALTER TABLE public.scenarios ADD COLUMN image_path text
  CHECK (image_path ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp)$');

CREATE INDEX scenarios_image_path_idx ON public.scenarios (image_path)
  WHERE image_path IS NOT NULL;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('scenario-images', 'scenario-images', false, 5242880,
  ARRAY['image/png', 'image/jpeg', 'image/webp']);

CREATE POLICY scenario_images_staff_upload ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'scenario-images' AND (SELECT public.is_cac_staff())
    AND name ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(png|jpg|webp)$'
  );

CREATE POLICY scenario_images_published_read ON storage.objects
  FOR SELECT TO anon, authenticated
  USING (
    bucket_id = 'scenario-images' AND EXISTS (
      SELECT 1 FROM public.scenarios s
      JOIN public.content_versions v USING (version_id)
      WHERE s.image_path = storage.objects.name
        AND v.status = 'published' AND v.published_at IS NOT NULL
    )
  );

CREATE POLICY scenario_images_staff_read ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'scenario-images' AND (SELECT public.is_cac_staff()));

-- Keep the existing content RPC for clients that don't edit images. Its draft
-- checks, revision lock and changes all run in the same transaction as the image update.
CREATE FUNCTION public.cms_save_scenario_with_image(
  p_version uuid, p_revision integer, p_request uuid, p_scenario uuid,
  p_title text, p_description text, p_category uuid, p_persona uuid,
  p_schedule text, p_day integer, p_choices jsonb, p_facts jsonb, p_image_path text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  saved jsonb;
BEGIN
  PERFORM cms_private.require_staff();
  IF p_image_path IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM storage.objects
    WHERE bucket_id = 'scenario-images' AND name = p_image_path
  ) THEN
    RAISE EXCEPTION 'Scenario image upload is missing';
  END IF;

  saved := public.cms_save_scenario_content(
    p_version, p_revision, p_request, p_scenario, p_title, p_description,
    p_category, p_persona, p_schedule, p_day, p_choices, p_facts
  );

  UPDATE public.scenarios SET image_path = p_image_path
  WHERE version_id = p_version AND scenario_id = (saved->>'scenario_id')::uuid;
  IF NOT FOUND THEN RAISE EXCEPTION 'Saved scenario not found in the draft'; END IF;
  RETURN saved;
END;
$function$;

REVOKE ALL ON FUNCTION public.cms_save_scenario_with_image(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb,text)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cms_save_scenario_with_image(uuid,integer,uuid,uuid,text,text,uuid,uuid,text,integer,jsonb,jsonb,text)
  TO authenticated;

-- Bills linked to a scenario use the same image on their choice screen.
CREATE FUNCTION public.bill_scenario_image(p_occurrence uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT CASE WHEN m.library_key = 'D013' AND p.current_job_id IS NULL
    THEN NULL ELSE s.image_path END
  FROM public.playthrough_expenses e
  JOIN public.playthroughs p USING (playthrough_id, version_id)
  JOIN public.scenario_bill_links l USING (expense_id, version_id)
  JOIN public.scenarios s ON s.scenario_id = l.scenario_id AND s.version_id = l.version_id
  LEFT JOIN public.scenario_library_metadata m ON m.scenario_id = s.scenario_id AND m.version_id = s.version_id
  WHERE e.playthrough_expense_id = p_occurrence AND p.owner_user_id = auth.uid()
    AND p.session_id IS NULL AND public.is_individual_player()
  ORDER BY s.scenario_id LIMIT 1
$function$;

REVOKE ALL ON FUNCTION public.bill_scenario_image(uuid) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.bill_scenario_image(uuid) TO authenticated;

DO $migration$
DECLARE
  individual text := pg_get_functiondef('public.get_bill_snapshot(uuid)'::regprocedure);
  group_snapshot text := pg_get_functiondef('group_private.bill_snapshot(public.group_sessions)'::regprocedure);
  individual_anchor constant text := $anchor$public.bill_description(e.playthrough_expense_id))$anchor$;
  group_anchor constant text := $anchor$'description', ($anchor$;
BEGIN
  IF strpos(individual, individual_anchor) = 0 OR strpos(group_snapshot, group_anchor) = 0 THEN
    RAISE EXCEPTION 'Bill snapshot definition has changed';
  END IF;
  EXECUTE replace(individual, individual_anchor,
    $patch$public.bill_description(e.playthrough_expense_id), 'image_path', public.bill_scenario_image(e.playthrough_expense_id))$patch$);
  EXECUTE replace(group_snapshot, group_anchor, $patch$
    'imagePath', (
      SELECT q.image_path FROM public.scenario_bill_links l
      JOIN public.scenarios q USING (scenario_id, version_id)
      WHERE l.version_id = s.version_id AND l.expense_id = b.expense_id
      ORDER BY q.scenario_id LIMIT 1
    ), 'description', ($patch$);
END;
$migration$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
WHERE signature IN (
  'public.get_bill_snapshot(uuid)',
  'group_private.bill_snapshot(public.group_sessions)'
);

NOTIFY pgrst, 'reload schema';
COMMIT;
