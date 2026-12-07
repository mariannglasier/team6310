BEGIN;

-- Popup IDs are stable across editions. The existing content copier remaps
-- their causes, while the numerical copier can retain the popup destination ID.
DO $migration$
DECLARE
  edit record;
  body text;
  destination_check text;
  publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
  publisher_hash text := md5(pg_get_functiondef(publisher));
BEGIN
  IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE to_regprocedure(signature) = publisher AND definition_hash = publisher_hash)
  THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

  SELECT conname INTO STRICT destination_check
  FROM pg_constraint
  WHERE conrelid = 'cms_private.numerical_associations'::regclass AND contype = 'c'
    AND pg_get_constraintdef(oid) LIKE '%table_name%column_name%';
  EXECUTE format('ALTER TABLE cms_private.numerical_associations DROP CONSTRAINT %I', destination_check);
  ALTER TABLE cms_private.numerical_associations ADD CONSTRAINT numerical_associations_destination_check
    CHECK ((table_name, column_name) IN (
      ('jobs','median_hourly_wage'), ('scenario_edition_prices','clothing_cost'),
      ('persona_expenses','amount'), ('persona_expenses','late_fee_amount'),
      ('choices','balance_change'), ('choices','upfront_cost'), ('popup_events','balance_change')
    ));

  FOR edit IN SELECT * FROM (VALUES
    ('cms_private.content_row(uuid,text,uuid)',
      $old$WHEN 'choices' THEN 'choice_id'$old$,
      $new$WHEN 'popup_events' THEN 'popup_event_id' WHEN 'choices' THEN 'choice_id'$new$),
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
      $old$(('choices','balance_change'),$old$,
      $new$(('popup_events','balance_change'),('choices','balance_change'),$new$),
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
      $old$ IF destination IS NULL THEN RETURN '[]'; END IF;$old$,
      $new$ IF destination IS NULL THEN RETURN '[]'; END IF;
 IF p_table='popup_events' OR (p_table='choices' AND EXISTS (
   SELECT FROM public.scenario_library_metadata m WHERE m.version_id=p_version
     AND m.scenario_id=(destination->>'scenario_id')::uuid AND m.library_key='D005'
 )) THEN
   RETURN CASE WHEN cms_private.publication_money((destination->>p_column)::numeric)
     THEN cms_private.general_cpi_options() ELSE '[]'::jsonb END;
 END IF;$new$),
    ('public.cms_numerical_field_details(uuid,text,uuid,text)',
      $old$(('choices','balance_change'),$old$,
      $new$(('popup_events','balance_change'),('choices','balance_change'),$new$),
    ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
      $old$r:=cms_private.content_row(p_version,p_table,p_row);$old$,
      $new$r:=cms_private.content_row(p_version,p_table,p_row);
 IF p_table='popup_events' AND (p_column IS DISTINCT FROM 'balance_change'
   OR p_definition->>'kind' IS DISTINCT FROM 'general-cpi') THEN
   RAISE EXCEPTION 'Popup balance changes only support CPI price adjustments';
 END IF;$new$),
    ('public.cms_numerical_overview(uuid)',
      $old$     SELECT 'jobs',job_id$old$,
      $new$     SELECT 'popup_events',e.popup_event_id,'Popup Events',
       coalesce(nullif(e.description,''),c.choice_text,b.name,'Hidden popup event'),NULL,ARRAY['balance_change']
     FROM public.popup_events e
     LEFT JOIN public.choices c ON c.version_id=e.version_id AND c.choice_id=e.cause_choice_id
     LEFT JOIN public.persona_expenses b ON b.version_id=e.version_id AND b.expense_id=e.cause_bill_expense_id
     WHERE e.version_id=p_version
     UNION ALL
     SELECT 'jobs',job_id$new$),
    ('cms_private.copy_associations(uuid,uuid)',
      $old$THEN p_target ELSE l.draft_id END$old$,
      $new$THEN p_target WHEN a.table_name='popup_events' THEN a.row_id ELSE l.draft_id END$new$),
    ('cms_private.copy_associations(uuid,uuid)',
      $old$l.draft_id IS NOT NULL OR a.table_name='scenario_edition_prices'$old$,
      $new$l.draft_id IS NOT NULL OR a.table_name='scenario_edition_prices' OR
     (a.table_name='popup_events' AND EXISTS (SELECT FROM public.popup_events e
       WHERE e.version_id=p_target AND e.popup_event_id=a.row_id))$new$),
    ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)',
      $old$ IF cms_private.content_row(p_target,t,effect.row_id) @> jsonb_build_object(CASE t WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END,
 item->(CASE t WHEN 'jobs' THEN 'job_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END)) THEN$old$,
      $new$ IF effect.row_id=(item->>(CASE t
   WHEN 'popup_events' THEN 'popup_event_id' WHEN 'jobs' THEN 'job_id'
   WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' ELSE 'version_id' END))::uuid THEN$new$),
    ('public.publish_scenario_source_edition(jsonb)',
      $old$key:=CASE a.table_name WHEN 'jobs'$old$,
      $new$key:=CASE a.table_name WHEN 'popup_events' THEN 'popup_event_id' WHEN 'jobs'$new$),
    ('cms_private.mark_numerical_destination_missing()',
      $old$CASE TG_TABLE_NAME WHEN 'jobs'$old$,
      $new$CASE TG_TABLE_NAME WHEN 'popup_events' THEN 'popup_event_id' WHEN 'jobs'$new$)
  ) AS changes(signature, before_text, after_text)
  LOOP
    body := replace(pg_get_functiondef(to_regprocedure(edit.signature)), E'\r\n', E'\n');
    IF body IS NULL OR length(body)-length(replace(body,edit.before_text,''))<>length(edit.before_text)
    THEN RAISE EXCEPTION 'Popup numerical integration drift for % (anchor: %)',edit.signature,edit.before_text; END IF;
    EXECUTE replace(body,edit.before_text,edit.after_text);
  END LOOP;

  UPDATE cms_private.publication_runtime_contract
  SET definition_hash=md5(pg_get_functiondef(publisher))
  WHERE to_regprocedure(signature)=publisher AND definition_hash=publisher_hash;
END $migration$;

CREATE TRIGGER cms_numerical_override AFTER UPDATE OF balance_change ON public.popup_events
FOR EACH ROW WHEN (OLD.balance_change IS DISTINCT FROM NEW.balance_change)
EXECUTE FUNCTION cms_private.track_numerical_override();

CREATE TRIGGER cms_numerical_missing AFTER DELETE ON public.popup_events
FOR EACH ROW EXECUTE FUNCTION cms_private.mark_numerical_destination_missing();

NOTIFY pgrst,'reload schema';
COMMIT;
