BEGIN;

CREATE FUNCTION public.cms_save_clothing_price(
  p_version uuid, p_revision integer, p_request uuid, p_amount text
) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  workspace cms_private.workspaces;
  receipt cms_private.receipts;
  payload jsonb := jsonb_build_array('clothing_price', p_revision, p_amount);
  amount numeric;
BEGIN
  PERFORM cms_private.require_staff();
  PERFORM set_config('lock_timeout', '5s', true);
  SELECT * INTO STRICT workspace FROM cms_private.workspaces
  WHERE version_id = p_version FOR UPDATE;

  SELECT * INTO receipt FROM cms_private.receipts
  WHERE version_id = p_version AND request_id = p_request;
  IF FOUND THEN
    IF receipt.actor IS DISTINCT FROM auth.uid() OR receipt.payload IS DISTINCT FROM payload THEN
      RAISE EXCEPTION 'Request reused with different input';
    END IF;
    RETURN (receipt.result #>> '{}')::integer;
  END IF;
  IF p_request IS NULL OR workspace.revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE='40001';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.content_versions
    WHERE version_id = p_version AND cms_managed AND status = 'draft' AND published_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  IF p_amount IS NULL OR p_amount !~ '^[0-9]{1,6}(\.[0-9]{1,2})?$' THEN
    RAISE EXCEPTION 'Enter a positive price below one million dollars with at most two decimal places';
  END IF;
  amount := p_amount::numeric;
  IF amount <= 0 THEN
    RAISE EXCEPTION 'Enter a positive price';
  END IF;

  -- Updating the existing destination uses the regular content and override guards.
  UPDATE public.scenario_edition_prices
  SET clothing_cost = amount WHERE version_id = p_version;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This draft has no interview clothing price';
  END IF;
  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now()
  WHERE version_id = p_version;
  INSERT INTO cms_private.receipts
  VALUES (p_version, p_request, auth.uid(), payload, to_jsonb(p_revision + 1), now());
  RETURN p_revision + 1;
END $$;

REVOKE ALL ON FUNCTION public.cms_save_clothing_price(uuid,integer,uuid,text)
FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_save_clothing_price(uuid,integer,uuid,text) TO authenticated;

NOTIFY pgrst,'reload schema';
COMMIT;
