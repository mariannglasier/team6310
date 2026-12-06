BEGIN;

ALTER TABLE public.personas
 ADD COLUMN image_path text CHECK (image_path ~ '^[0-9a-f-]{36}\.(png|jpg|webp)$'),
 ADD COLUMN tone text CHECK (tone ~ '^#[0-9a-fA-F]{6}$');

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('persona-images', 'persona-images', false, 5242880,
 ARRAY['image/png', 'image/jpeg', 'image/webp']);

CREATE POLICY persona_images_staff_upload ON storage.objects
 FOR INSERT TO authenticated
 WITH CHECK (bucket_id = 'persona-images' AND (SELECT public.is_cac_staff())
   AND name ~ '^[0-9a-f-]{36}\.(png|jpg|webp)$');

-- Persona RLS limits player reads to published editions. Assets have no
-- client update/delete policy because earlier editions can still reference them.
CREATE POLICY persona_images_read ON storage.objects
 FOR SELECT TO anon, authenticated
 USING (bucket_id = 'persona-images' AND EXISTS (
   SELECT FROM public.personas p WHERE p.image_path = storage.objects.name
 ));
CREATE POLICY persona_images_staff_read ON storage.objects
 FOR SELECT TO authenticated
 USING (bucket_id = 'persona-images' AND (SELECT public.is_cac_staff()));

CREATE INDEX personas_image_path_idx ON public.personas (image_path)
 WHERE image_path IS NOT NULL;

DO $migration$
DECLARE
 fn regprocedure := 'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)'::regprocedure;
 body text := pg_get_functiondef(fn);
 patch record;
BEGIN
 FOR patch IN SELECT * FROM (VALUES
   -- Insert appearance fields before the existing fields so installations with
   -- CAC financial assistance retain their validation and persistence.
   ($a$('name','description','general_starting_balance','has_english_skills','has_computer_skills'$a$,
    $b$('image_path','tone','name','description','general_starting_balance','has_english_skills','has_computer_skills'$b$),
   ($a$  updated := jsonb_populate_record(prior, p_fields);$a$, $b$  updated := jsonb_populate_record(prior, p_fields);
  IF p_fields ? 'image_path' AND updated.image_path IS NOT NULL AND NOT EXISTS (
    SELECT FROM storage.objects WHERE bucket_id = 'persona-images' AND name = updated.image_path
  ) THEN RAISE EXCEPTION 'Persona image upload is missing'; END IF;$b$),
   ($a$weekly_income,starting_job_id,has_english_skills,has_computer_skills$a$,
    $b$image_path,tone,weekly_income,starting_job_id,has_english_skills,has_computer_skills$b$),
   ($a$0,NULL,updated.has_english_skills,updated.has_computer_skills$a$,
    $b$updated.image_path,updated.tone,0,NULL,updated.has_english_skills,updated.has_computer_skills$b$),
   ($a$has_computer_skills = updated.has_computer_skills$a$,
    $b$has_computer_skills = updated.has_computer_skills,
      image_path = updated.image_path, tone = updated.tone$b$)
 ) AS replacements(old_text, new_text)
 LOOP
   IF length(body) - length(replace(body, patch.old_text, '')) <> length(patch.old_text) THEN
     RAISE EXCEPTION 'Persona save definition changed: %', patch.old_text;
   END IF;
   body := replace(body, patch.old_text, patch.new_text);
 END LOOP;
 EXECUTE body;
END $migration$;

-- Appearance does not affect household economics.
DO $migration$
DECLARE
 body text := pg_get_functiondef('cms_private.invalidate_household_associations()'::regprocedure);
 anchor text := 'ARRAY[''name'',''persona_id'',''version_id''';
BEGIN
 IF length(body) - length(replace(body, anchor, '')) <> 2 * length(anchor) THEN
   RAISE EXCEPTION 'Household invalidation definition changed';
 END IF;
 EXECUTE replace(body, anchor, anchor || ',''image_path'',''tone''');
END $migration$;

-- Group appearance follows the participant's persona in the session edition.
DO $migration$
DECLARE
 body text := pg_get_functiondef('group_private.read_session_state_setup(uuid)'::regprocedure);
 anchor text := '''householdName'', own_household,';
BEGIN
 IF strpos(body, anchor) = 0 THEN RAISE EXCEPTION 'Group setup state definition changed'; END IF;
 EXECUTE replace(body, anchor, anchor || $fields$
    'householdImagePath', (select image_path from public.personas where persona_id = own_persona and version_id = s.version_id),
    'householdTone', (select tone from public.personas where persona_id = own_persona and version_id = s.version_id),
 $fields$);
END $migration$;

NOTIFY pgrst, 'reload schema';
COMMIT;
