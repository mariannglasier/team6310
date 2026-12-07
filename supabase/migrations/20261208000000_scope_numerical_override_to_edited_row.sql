BEGIN;

CREATE OR REPLACE FUNCTION cms_private.track_numerical_override() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  association cms_private.numerical_associations;
  old_row jsonb := to_jsonb(OLD);
  new_row jsonb := to_jsonb(NEW);
  row_key text := CASE TG_TABLE_NAME
    WHEN 'jobs' THEN 'job_id'
    WHEN 'choices' THEN 'choice_id'
    WHEN 'persona_expenses' THEN 'expense_id'
    WHEN 'scenario_edition_prices' THEN 'version_id'
  END;
BEGIN
  IF EXISTS (
    SELECT 1 FROM cms_private.maintenance_capabilities
    WHERE version_id = NEW.version_id AND transaction_id = pg_current_xact_id()
  ) THEN RETURN NEW; END IF;

  FOR association IN
    SELECT * FROM cms_private.numerical_associations
    WHERE version_id = NEW.version_id AND table_name = TG_TABLE_NAME
      AND row_id = (new_row->>row_key)::uuid
  LOOP
    IF association.status = 'confirmed'
      AND old_row->association.column_name IS DISTINCT FROM new_row->association.column_name
    THEN
      RAISE EXCEPTION 'Pause automatic updates before editing this amount' USING ERRCODE = '22023';
    END IF;

    IF old_row->>'persona_id' IS DISTINCT FROM new_row->>'persona_id'
      OR old_row->>'soc_code' IS DISTINCT FROM new_row->>'soc_code'
      OR old_row->>'area_code' IS DISTINCT FROM new_row->>'area_code'
      OR old_row->>'scenario_id' IS DISTINCT FROM new_row->>'scenario_id'
    THEN
      UPDATE cms_private.numerical_associations SET status = 'ambiguous'
      WHERE version_id = association.version_id AND association_id = association.association_id;
    END IF;

    IF old_row->>'response_text' IS DISTINCT FROM new_row->>'response_text' THEN
      UPDATE cms_private.numerical_associations SET tax_copy_approved = false
      WHERE version_id = association.version_id AND association_id = association.association_id;
    END IF;
  END LOOP;
  RETURN NEW;
END $$;

COMMIT;
