BEGIN;
SET LOCAL lock_timeout = '5s';

-- Removes one reporting year of CAC facts from a CMS draft, so the draft's edition holds only the
-- years that should be published. Later publication renders connected scenario text from the
-- latest year that remains. The shared registry is not changed here; publication mirrors values
-- and never deletes, so removing a year from the registry needs its own reviewed step.

CREATE FUNCTION public.cms_remove_cac_fact_year(
  p_version uuid, p_revision integer, p_request uuid, p_year integer
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  w cms_private.workspaces;
  removed integer;
BEGIN
  PERFORM cms_private.require_staff();
  IF NOT EXISTS (SELECT 1 FROM public.content_versions
    WHERE version_id = p_version AND cms_managed AND status = 'draft' AND published_at IS NULL) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id = p_version FOR UPDATE;
  IF p_request IS NULL THEN RAISE EXCEPTION 'Request ID required'; END IF;
  IF w.revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE = '40001';
  END IF;
  IF p_year IS NULL OR p_year NOT BETWEEN 2000 AND extract(year FROM now())::integer + 1 THEN
    RAISE EXCEPTION 'Enter a reporting year from 2000 to %.', extract(year FROM now())::integer + 1;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM cms_private.cac_facts(p_version) c WHERE c.reporting_year = p_year) THEN
    RAISE EXCEPTION 'No CAC facts are stored for %.', p_year;
  END IF;

  -- Like a first edit, store the draft's complete set before removing rows from it.
  IF NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = p_version) THEN
    INSERT INTO public.cac_edition_facts (version_id, service_key, fact_key, fact_title, reporting_year, value, unit, last_updated_at)
    SELECT p_version, c.service_key, c.fact_key, c.fact_title, c.reporting_year, c.value, c.unit, c.last_updated_at
    FROM cms_private.cac_facts(p_version) c;
  END IF;

  DELETE FROM public.cac_edition_facts WHERE version_id = p_version AND reporting_year = p_year;
  GET DIAGNOSTICS removed = ROW_COUNT;

  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now()
  WHERE version_id = p_version RETURNING revision INTO w.revision;
  RETURN jsonb_build_object('removed', removed, 'revision', w.revision);
END $$;

REVOKE ALL ON FUNCTION public.cms_remove_cac_fact_year(uuid, integer, uuid, integer) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cms_remove_cac_fact_year(uuid, integer, uuid, integer) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
