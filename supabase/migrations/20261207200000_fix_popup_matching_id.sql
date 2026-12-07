BEGIN;

-- Leave matching_id out of the insert so PostgreSQL assigns it on creation.
-- The existing conflict update keeps the saved identity on edits.
DO $migration$
DECLARE
  definition text := pg_get_functiondef(
    'public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)'::regprocedure
  );
  old_insert constant text := 'insert into public.popup_events values (event.*)';
BEGIN
  IF strpos(definition, old_insert) = 0 THEN
    RAISE EXCEPTION 'Popup write definition drift';
  END IF;

  EXECUTE replace(definition, old_insert, $insert$
    insert into public.popup_events (
      version_id, popup_event_id, cause_choice_id, cause_bill_expense_id,
      delay_in_days, visible, description, missed_work_days, weekly_pay_effect,
      weekly_pay_change, balance_change
    ) values (
      event.version_id, event.popup_event_id, event.cause_choice_id, event.cause_bill_expense_id,
      event.delay_in_days, event.visible, event.description, event.missed_work_days,
      event.weekly_pay_effect, event.weekly_pay_change, event.balance_change
    )$insert$);
END $migration$;

COMMIT;
