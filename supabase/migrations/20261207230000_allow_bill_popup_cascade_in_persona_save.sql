BEGIN;

DO $migration$
DECLARE
  body text := pg_get_functiondef(
    'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)'::regprocedure
  );
  anchor constant text :=
    $$FOR dependency IN SELECT * FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass LOOP$$;
BEGIN
  IF strpos(body, anchor) = 0 THEN
    RAISE EXCEPTION 'Persona expense dependency check definition drift';
  END IF;

  EXECUTE replace(body, anchor, $query$
    FOR dependency IN
      SELECT * FROM pg_constraint
      WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass
        AND NOT (conrelid = 'public.popup_events'::regclass
          AND conname = 'popup_events_cause_bill' AND confdeltype = 'c')
    LOOP$query$);
END $migration$;

COMMIT;
