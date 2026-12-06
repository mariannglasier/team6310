BEGIN;

-- Remove wording-dependent checks without replacing the installed publication
-- lifecycle. Exact anchors make unexpected function versions fail closed.
DO $migration$
DECLARE
  rule record;
  original text;
  revised text;
  publisher constant text := 'public.publish_scenario_source_edition(jsonb)';
  publisher_before text := md5(pg_get_functiondef(to_regprocedure(publisher)));
BEGIN
  IF EXISTS (
    SELECT 1 FROM cms_private.publication_runtime_contract
    WHERE signature = publisher AND definition_hash IS DISTINCT FROM publisher_before
  ) THEN
    RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract';
  END IF;

  FOR rule IN SELECT * FROM (VALUES
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
     $before$coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]'
    OR coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
    OR EXISTS$before$, 'EXISTS'),
    ('cms_private.staff_calculations(uuid,text,uuid,text)',
     $before$(m.library_key='D005' OR sc.title='Time to file taxes')$before$, $after$m.library_key='D005'$after$),
    ('public.cms_numerical_field_review(uuid,text,uuid,text)',
     $before$(m.library_key='D005' OR s.title='Time to file taxes')$before$, $after$m.library_key='D005'$after$),
    ('public.cms_numerical_field_review(uuid,text,uuid,text)',
     $before$     ELSIF coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
        OR coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]' THEN
       reason:='The saved choice or response names a fixed dollar amount. Automatic updates require wording that remains accurate when the value changes.';
$before$, ''),
    ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
     $before$ IF p_tax_copy_approved AND p_table='choices' AND r->>'response_text' ~ '\$[[:space:]]*[0-9]' THEN RAISE EXCEPTION 'Amount-neutral approved response required'; END IF;
$before$, ''),
    ('public.numerical_refresh_state()',
     $before$(a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(v,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]'))$before$,
     $after$a.definition->>'kind'='tax'$after$),
    (publisher,
     $before$(a.definition->>'kind'='tax' OR (a.table_name='choices' AND cms_private.content_row(source,a.table_name,a.row_id)->>'response_text' ~ '\$[[:space:]]*[0-9]'))$before$,
     $after$a.definition->>'kind'='tax'$after$)
  ) AS changes(signature, old_text, new_text)
  LOOP
    original := pg_get_functiondef(to_regprocedure(rule.signature));
    revised := replace(original, rule.old_text, rule.new_text);
    IF original IS NULL OR
       (length(original) - length(replace(original, rule.old_text, ''))) <> length(rule.old_text)
    THEN
      RAISE EXCEPTION 'Unexpected numerical function definition: %', rule.signature;
    END IF;
    EXECUTE revised;
  END LOOP;

  -- Publication preflight pins the publisher's exact definition. Advance only
  -- its active runtime pin. Historical installation receipts remain immutable.
  UPDATE cms_private.publication_runtime_contract
  SET definition_hash = md5(pg_get_functiondef(to_regprocedure(publisher)))
  WHERE signature = publisher AND definition_hash = publisher_before;
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
