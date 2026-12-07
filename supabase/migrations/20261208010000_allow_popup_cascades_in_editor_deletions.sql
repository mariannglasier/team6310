BEGIN;

DO $migration$
DECLARE
  edit record;
  body text;
  anchor constant text :=
    $$FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned) LOOP$$;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    ('public.cms_delete_scenario(uuid,integer,uuid,uuid)', 'popup_events_cause_choice'),
    ('public.cms_delete_persona(uuid,integer,uuid,uuid)', 'popup_events_cause_bill')
  ) AS targets(signature, constraint_name)
  LOOP
    body := pg_get_functiondef(edit.signature::regprocedure);
    IF strpos(body, anchor) = 0 THEN
      RAISE EXCEPTION 'Editor deletion dependency check definition drift in %', edit.signature;
    END IF;

    EXECUTE replace(body, anchor, format($query$
      FOR x IN SELECT * FROM pg_constraint
      WHERE contype='f' AND confrelid=ANY(owned)
        AND NOT (conrelid='public.popup_events'::regclass
          AND conname=%L AND confdeltype='c')
      LOOP$query$, edit.constraint_name));
  END LOOP;
END $migration$;

COMMIT;
