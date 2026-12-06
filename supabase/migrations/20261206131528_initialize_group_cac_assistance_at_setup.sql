BEGIN;
SET LOCAL lock_timeout = '5s';

-- Group setup inserts the lobby first and applies the host's mode afterward.
CREATE OR REPLACE FUNCTION group_private.initialize_cac_assistance() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.cac_assistance_balance := CASE WHEN NEW.cac_support_enabled THEN 0 END;
  ELSIF OLD.round_state = 'lobby' AND OLD.selected_persona_id IS NULL
    AND NEW.selected_persona_id IS NULL
    AND NEW.cac_support_enabled IS DISTINCT FROM OLD.cac_support_enabled THEN
    NEW.cac_assistance_balance := CASE WHEN NEW.cac_support_enabled THEN 0 END;
  ELSIF OLD.cac_assistance_balance IS NOT NULL
    AND OLD.selected_persona_id IS NULL AND NEW.selected_persona_id IS NOT NULL THEN
    SELECT p.cac_financial_assistance_amount INTO STRICT NEW.cac_assistance_balance
    FROM public.personas p WHERE p.persona_id = NEW.selected_persona_id AND p.version_id = NEW.version_id;
  END IF;
  RETURN NEW;
END
$$;

CREATE OR REPLACE TRIGGER initialize_group_cac_assistance
BEFORE INSERT OR UPDATE OF selected_persona_id, cac_support_enabled ON public.group_sessions
FOR EACH ROW EXECUTE FUNCTION group_private.initialize_cac_assistance();

NOTIFY pgrst, 'reload schema';
COMMIT;
