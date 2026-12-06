\set ON_ERROR_STOP on
BEGIN;

SELECT user_id AS staff_id FROM public.cac_staff WHERE active LIMIT 1 \gset
SELECT set_config('request.jwt.claim.sub', :'staff_id', true);
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SET LOCAL ROLE authenticated;
INSERT INTO storage.objects (bucket_id, name, created_at, updated_at) VALUES
  ('persona-images', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png', now() - interval '8 days', now() - interval '8 days'),
  ('persona-images', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp', now() - interval '8 days', now() - interval '8 days'),
  ('persona-images', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee.png', now() - interval '8 days', now() - interval '8 days');
RESET ROLE;

DO $$
DECLARE
 latest uuid;
 source uuid;
 persona uuid;
 draft uuid;
 draft_persona uuid;
 saved jsonb;
 report jsonb;
 claim jsonb;
 orphan constant text := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee.png';
 fields jsonb := '{"name":"Appearance fixture","description":"Fixture","general_starting_balance":"100",
     "has_english_skills":true,"has_computer_skills":false,
     "image_path":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png","tone":"#123456"}';
 has_cac_amount boolean := EXISTS (
   SELECT 1 FROM information_schema.columns
   WHERE table_schema = 'public' AND table_name = 'personas'
     AND column_name = 'cac_financial_assistance_amount'
 );
BEGIN
 SELECT version_id INTO STRICT latest FROM public.content_versions
 WHERE status = 'published' AND published_at IS NOT NULL ORDER BY version_number DESC LIMIT 1;
 source := public.cms_create_draft(latest, 'Persona appearance source fixture', gen_random_uuid());
 IF has_cac_amount THEN
   fields := fields || '{"cac_financial_assistance_amount":"25.50"}';
 END IF;
 saved := public.cms_save_persona_bundle(source, 0, gen_random_uuid(), NULL, fields, '[]');
 persona := (saved->>'persona_id')::uuid;
 report := public.cms_publication_preflight(source);
 PERFORM public.cms_publish_draft(source, 1, gen_random_uuid(), report->>'validator', report->'heads');

 draft := public.cms_create_draft(source, 'Persona appearance fixture', gen_random_uuid());
 SELECT persona_id INTO STRICT draft_persona FROM public.personas
 WHERE version_id = draft AND name = 'Appearance fixture';
 ASSERT (SELECT image_path = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png' AND tone = '#123456'
   FROM public.personas WHERE persona_id = draft_persona);

 BEGIN
   PERFORM public.cms_save_persona_bundle(draft, 0, gen_random_uuid(), draft_persona,
     '{"image_path":"cccccccc-cccc-cccc-cccc-cccccccccccc.jpg"}', '[]');
   RAISE EXCEPTION 'Missing upload was accepted';
 EXCEPTION WHEN raise_exception THEN
   IF SQLERRM <> 'Persona image upload is missing' THEN RAISE; END IF;
 END;

 saved := public.cms_save_persona_bundle(draft, 0, gen_random_uuid(), draft_persona,
   '{"image_path":"bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp","tone":"#ABCDEF"}', '[]');
 ASSERT (saved->>'revision')::integer = 1;
 ASSERT EXISTS (
   SELECT FROM jsonb_array_elements(public.cms_read_draft(draft)->'personas') p
   WHERE p->>'persona_id' = draft_persona::text AND p->>'tone' = '#ABCDEF'
     AND p->>'image_path' = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp'
 );
 ASSERT (SELECT image_path = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png' AND tone = '#123456'
   FROM public.personas WHERE persona_id = persona);
 IF has_cac_amount THEN
   ASSERT (SELECT (to_jsonb(p)->>'cac_financial_assistance_amount')::numeric = 25.50
     FROM public.personas p WHERE p.persona_id = persona);
   ASSERT (SELECT (to_jsonb(p)->>'cac_financial_assistance_amount')::numeric = 25.50
     FROM public.personas p WHERE p.persona_id = draft_persona);
 END IF;

 BEGIN
   PERFORM public.cms_save_persona_bundle(draft, 1, gen_random_uuid(), draft_persona,
     '{"tone":"blue"}', '[]');
   RAISE EXCEPTION 'Invalid RGB color was accepted';
 EXCEPTION WHEN check_violation THEN NULL;
 END;

 IF to_regprocedure('public.list_persona_image_cleanup()') IS NOT NULL THEN
   ASSERT NOT has_function_privilege('authenticated', 'public.claim_persona_image_cleanup(text)', 'EXECUTE');
   ASSERT has_function_privilege('service_role', 'public.claim_persona_image_cleanup(text)', 'EXECUTE');
   ASSERT public.claim_persona_image_cleanup('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png') IS NULL;
   ASSERT public.claim_persona_image_cleanup('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp') IS NULL;
   claim := public.claim_persona_image_cleanup(orphan);
   ASSERT (claim->>'object_exists')::boolean;
   ASSERT public.claim_persona_image_cleanup(orphan) IS NULL, 'Only one active claim is allowed';
   ASSERT NOT public.finish_persona_image_cleanup(orphan, (claim->>'token')::uuid), 'Cannot finish before Storage removes the object';
   BEGIN
     PERFORM public.cms_save_persona_bundle(draft, 1, gen_random_uuid(), draft_persona,
       jsonb_build_object('image_path', orphan), '[]');
     RAISE EXCEPTION 'Claimed image was attached to a persona';
   EXCEPTION WHEN check_violation THEN
     ASSERT SQLERRM = 'Persona image is unavailable. Upload a new image.';
   END;
 END IF;
END $$;

SELECT set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
SET LOCAL ROLE authenticated;
DO $$
BEGIN
 ASSERT (SELECT count(*) = 1 FROM storage.objects WHERE bucket_id = 'persona-images'
   AND name IN ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp'));
 BEGIN
   INSERT INTO storage.objects (bucket_id, name)
   VALUES ('persona-images', 'dddddddd-dddd-dddd-dddd-dddddddddddd.png');
   RAISE EXCEPTION 'Nonstaff upload was accepted';
 EXCEPTION WHEN insufficient_privilege THEN NULL;
 END;
END $$;
RESET ROLE;
SET LOCAL ROLE anon;
DO $$
BEGIN
 ASSERT (SELECT count(*) = 1 FROM storage.objects WHERE bucket_id = 'persona-images'
   AND name IN ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa.png', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb.webp'));
END $$;

ROLLBACK;
