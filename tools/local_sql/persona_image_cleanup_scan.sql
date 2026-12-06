SELECT
  object.name AS object_path,
  greatest(object.created_at, object.updated_at) AS last_changed_at
FROM storage.objects AS object
WHERE object.bucket_id = 'persona-images'
  AND greatest(object.created_at, object.updated_at)
    <= statement_timestamp() - interval '168 hours'
  AND NOT EXISTS (
    SELECT 1
    FROM public.personas AS persona
    WHERE persona.image_path = object.name
  )
ORDER BY last_changed_at, object_path;
