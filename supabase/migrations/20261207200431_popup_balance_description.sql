BEGIN;

-- Format at delivery time so every edition can use its own saved amount.
-- Leave the authored description and immutable edition rows intact.
CREATE FUNCTION popup_private.display_description(description text, balance_change numeric)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path='' AS $$
  SELECT CASE WHEN coalesce(balance_change,0)=0 THEN description
    ELSE concat_ws(E'\n\n',nullif(description,''), 'Your balance changed by '
      || CASE WHEN balance_change<0 THEN '-$' ELSE '$' END
      || to_char(abs(balance_change),'FM999,999,999,990.00') || ' dollars.')
    END
$$;

REVOKE ALL ON FUNCTION popup_private.display_description(text,numeric)
FROM PUBLIC,anon,authenticated,service_role;

DO $integration$
DECLARE
  edit record;
  routine regprocedure;
  body text;
  prior_hash text;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    ('popup_private.process_day(uuid,uuid,uuid,integer,numeric,numeric,numeric)',
      'effects.description := item.description;',
      'effects.description := popup_private.display_description(item.description,item.balance_change);'),
    ('group_private.read_session_state(uuid)',
      $old$'id', i.instance_id, 'description', e.description$old$,
      $new$'id', i.instance_id, 'description', popup_private.display_description(e.description,e.balance_change)$new$)
  ) AS edits(signature, before_text, after_text)
  LOOP
    routine := to_regprocedure(edit.signature);
    body := pg_get_functiondef(routine);
    prior_hash := md5(body);
    IF body IS NULL OR length(body)-length(replace(body,edit.before_text,''))<>length(edit.before_text)
      OR EXISTS (SELECT FROM cms_private.publication_runtime_contract c
        WHERE to_regprocedure(c.signature)=routine AND c.definition_hash IS DISTINCT FROM prior_hash)
    THEN RAISE EXCEPTION 'Popup description integration drift for %', edit.signature; END IF;
    EXECUTE replace(body,edit.before_text,edit.after_text);
    UPDATE cms_private.publication_runtime_contract c
    SET definition_hash=md5(pg_get_functiondef(routine))
    WHERE to_regprocedure(c.signature)=routine AND c.definition_hash=prior_hash;
  END LOOP;
END $integration$;

COMMIT;
