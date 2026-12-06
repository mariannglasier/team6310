BEGIN;

CREATE TABLE cms_private.persona_image_cleanup_claims (
  image_path text PRIMARY KEY,
  token uuid NOT NULL,
  retry_after timestamptz NOT NULL
);
REVOKE ALL ON cms_private.persona_image_cleanup_claims FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION cms_private.guard_persona_image_reference()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NEW.image_path IS NULL THEN RETURN NEW; END IF;
  IF TG_OP = 'UPDATE' AND NEW.image_path IS NOT DISTINCT FROM OLD.image_path THEN
    RETURN NEW;
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('persona-images/' || NEW.image_path, 0));
  IF EXISTS (
    SELECT FROM cms_private.persona_image_cleanup_claims WHERE image_path = NEW.image_path
  ) OR NOT EXISTS (
    SELECT FROM storage.objects WHERE bucket_id = 'persona-images' AND name = NEW.image_path
  ) THEN
    RAISE EXCEPTION 'Persona image is unavailable. Upload a new image.' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.guard_persona_image_reference() FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER persona_image_reference_guard
BEFORE INSERT OR UPDATE OF image_path ON public.personas
FOR EACH ROW EXECUTE FUNCTION cms_private.guard_persona_image_reference();

-- Keep the grace period and reference check shared between reports and claims.
CREATE FUNCTION cms_private.persona_image_cleanup_candidates()
RETURNS TABLE (image_path text, last_changed_at timestamptz)
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT o.name, greatest(o.created_at, o.updated_at)
  FROM storage.objects o
  WHERE o.bucket_id = 'persona-images'
    AND greatest(o.created_at, o.updated_at) <= statement_timestamp() - interval '168 hours'
    AND NOT EXISTS (SELECT FROM public.personas p WHERE p.image_path = o.name)
  UNION ALL
  SELECT c.image_path, NULL::timestamptz
  FROM cms_private.persona_image_cleanup_claims c
  WHERE NOT EXISTS (
    SELECT FROM storage.objects o WHERE o.bucket_id = 'persona-images' AND o.name = c.image_path
  )
$$;
REVOKE ALL ON FUNCTION cms_private.persona_image_cleanup_candidates() FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.list_persona_image_cleanup()
RETURNS TABLE (image_path text, last_changed_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT candidate.image_path, candidate.last_changed_at
  FROM cms_private.persona_image_cleanup_candidates() candidate
  WHERE NOT EXISTS (
    SELECT FROM cms_private.persona_image_cleanup_claims c
    WHERE c.image_path = candidate.image_path AND c.retry_after > statement_timestamp()
  )
  ORDER BY candidate.last_changed_at NULLS FIRST, candidate.image_path
  LIMIT 100
$$;

CREATE FUNCTION public.claim_persona_image_cleanup(p_image_path text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  claim_token uuid;
  changed_at timestamptz;
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('persona-images/' || p_image_path, 0));
  SELECT c.last_changed_at INTO changed_at
  FROM cms_private.persona_image_cleanup_candidates() c WHERE c.image_path = p_image_path;
  IF NOT FOUND THEN RETURN NULL; END IF;

  INSERT INTO cms_private.persona_image_cleanup_claims AS c (image_path, token, retry_after)
  VALUES (p_image_path, gen_random_uuid(), clock_timestamp() + interval '10 minutes')
  ON CONFLICT (image_path) DO UPDATE SET token = excluded.token, retry_after = excluded.retry_after
  WHERE c.retry_after <= clock_timestamp()
  RETURNING token INTO claim_token;
  IF NOT FOUND THEN RETURN NULL; END IF;
  RETURN jsonb_build_object('token', claim_token, 'object_exists', changed_at IS NOT NULL);
END $$;

CREATE FUNCTION public.finish_persona_image_cleanup(p_image_path text, p_token uuid)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('persona-images/' || p_image_path, 0));
  DELETE FROM cms_private.persona_image_cleanup_claims c
  WHERE c.image_path = p_image_path AND c.token = p_token
    AND NOT EXISTS (
      SELECT FROM storage.objects o WHERE o.bucket_id = 'persona-images' AND o.name = c.image_path
    );
  RETURN FOUND;
END $$;

REVOKE ALL ON FUNCTION public.list_persona_image_cleanup(),
 public.claim_persona_image_cleanup(text), public.finish_persona_image_cleanup(text, uuid)
 FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_persona_image_cleanup(),
 public.claim_persona_image_cleanup(text), public.finish_persona_image_cleanup(text, uuid)
 TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;
