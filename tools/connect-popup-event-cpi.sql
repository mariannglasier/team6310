\set ON_ERROR_STOP on
\if :{?apply}
\else
  \set apply false
\endif
\if :{?selections}
\else
  \set selections '{}'
\endif
\if :{?descriptions}
\else
  \set descriptions '{}'
\endif

-- psql -X -v draft_id=... -v revision=... -v staff_id=... -f tools/connect-popup-event-cpi.sql
-- Optional selections JSON maps popup UUIDs to CMS calculation keys, for example
-- {"00000000-0000-0000-0000-000000000001":"general-cpi-SAM"}.
-- Optional descriptions JSON maps popup UUIDs to exact replacement descriptions.
-- Add -v apply=true to save the previewed description changes and CPI selections.
BEGIN;
SELECT set_config('request.jwt.claims',
  jsonb_build_object('role','authenticated','sub',:'staff_id'::uuid,'is_anonymous',false)::text,true);
SELECT cms_private.require_staff();

CREATE TEMP TABLE popup_cpi_target ON COMMIT DROP AS
SELECT w.version_id,w.revision
FROM cms_private.workspaces w JOIN public.content_versions v USING(version_id)
WHERE w.version_id=:'draft_id'::uuid AND w.revision=:'revision'::integer
  AND v.status='draft' AND v.published_at IS NULL
FOR UPDATE OF w;

CREATE TEMP TABLE popup_cpi_selections ON COMMIT DROP AS
SELECT key::uuid AS popup_event_id,value AS calculation
FROM jsonb_each_text(:'selections'::jsonb);

CREATE TEMP TABLE popup_description_edits ON COMMIT DROP AS
SELECT key::uuid AS popup_event_id,value#>>'{}' AS description,
  jsonb_typeof(value) AS value_type
FROM jsonb_each(:'descriptions'::jsonb);

DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM popup_cpi_target) THEN
    RAISE EXCEPTION 'Draft or revision changed. Reload the draft and preview again.';
  END IF;
  IF EXISTS (SELECT FROM popup_cpi_selections s WHERE NOT EXISTS (
    SELECT FROM public.popup_events p JOIN popup_cpi_target t USING(version_id)
    WHERE p.popup_event_id=s.popup_event_id
      AND EXISTS (SELECT FROM jsonb_array_elements(
        cms_private.staff_calculations(p.version_id,'popup_events',p.popup_event_id,'balance_change')
      ) option WHERE option->>'key'=s.calculation)
  )) THEN RAISE EXCEPTION 'A selection has an invalid popup, amount, or CPI key'; END IF;
  IF EXISTS (SELECT FROM popup_description_edits edit WHERE edit.value_type<>'string' OR NOT EXISTS (
    SELECT FROM public.popup_events p JOIN popup_cpi_target t USING(version_id)
    WHERE p.popup_event_id=edit.popup_event_id AND nullif(btrim(edit.description),'') IS NOT NULL
  )) THEN RAISE EXCEPTION 'A description edit requires a popup in this draft and nonempty text'; END IF;
END $$;

CREATE TEMP TABLE popup_cpi_plan ON COMMIT DROP AS
WITH expressions AS (
  SELECT $money$(?:[+-]?\$[[:space:]]*[+-]?[0-9]+(?:,[0-9]{3})*(?:\.[0-9]+)?(?:[[:space:]]+(?:dollars?|USD)\M)?|\mUSD[[:space:]]+[+-]?[0-9]+(?:,[0-9]{3})*(?:\.[0-9]+)?|[+-]?[0-9]+(?:,[0-9]{3})*(?:\.[0-9]+)?[[:space:]]+(?:dollars?|USD)\M)$money$ AS price
), rules(calculation, pattern) AS (VALUES
  ('general-cpi-SEHA','\m(monthly rent|rent payment)\M'),
  ('general-cpi-SEHF01','\m(electricity bill|electric bill)\M'),
  ('general-cpi-SEHG','\m(water bill|sewer bill|trash bill)\M'),
  ('general-cpi-SEED','\m(phone bill|telephone bill)\M'),
  ('general-cpi-SAF11','\m(groceries|grocery bill)\M'),
  ('general-cpi-SEFV','\m(restaurant bill|restaurant meal|takeout)\M'),
  ('general-cpi-SAM','\m(medical bill|dental bill|clinic bill)\M'),
  ('general-cpi-SEEB','\m(tuition)\M')
)
SELECT p.popup_event_id,p.description AS original_description, proposed.description AS proposed_description,
  coalesce(proposed.description ~* expressions.price,false) AS needs_wording_review,
  p.visible,p.balance_change,
  CASE WHEN p.visible THEN popup_private.display_description(proposed.description,p.balance_change) END AS player_preview,
  a.status AS existing_status,a.definition->>'key' AS existing_calculation,
  coalesce(a.overridden,false) AS overridden,
  suggested.calculation AS suggested_calculation,
  coalesce(s.calculation,existing.calculation,suggested.calculation,'general-cpi') AS calculation
FROM popup_cpi_target t JOIN public.popup_events p USING(version_id)
LEFT JOIN popup_cpi_selections s USING (popup_event_id)
LEFT JOIN popup_description_edits edit USING (popup_event_id)
LEFT JOIN cms_private.numerical_associations a ON a.version_id=p.version_id
  AND a.table_name='popup_events' AND a.row_id=p.popup_event_id AND a.column_name='balance_change'
LEFT JOIN LATERAL (
  SELECT option->>'key' AS calculation
  FROM jsonb_array_elements(cms_private.general_cpi_options()) option
  WHERE option->'definition'=a.definition
) existing ON true
LEFT JOIN LATERAL (
  SELECT min(r.calculation) AS calculation
  FROM rules r WHERE p.description ~* r.pattern
  HAVING count(*)=1
) suggested ON p.balance_change<0
CROSS JOIN expressions
-- Keep the article and expense phrase in "a $32 late fee".
CROSS JOIN LATERAL (
  SELECT regexp_replace(p.description,
    '(\m(?:a|the|your)[[:space:]]+)('||expressions.price||')[[:space:]]+'||
    '((?:(?:late|service|repair|replacement|medical|dental|water|phone|grocery|restaurant)[[:space:]]+)?'||
    '(?:fee|charge|cost|refund|payment|credit|bill|deduction|penalty|deposit)\M)', '\1\3','gi') AS description
) noun_phrase
-- Use a generic object in "you paid $32" and "you were charged $32 for...".
CROSS JOIN LATERAL (
  SELECT coalesce(edit.description,regexp_replace(noun_phrase.description,
    '(\m(?:paid|pay|charged|charge|cost|costs|spent|spend|received|deducted|credited|refunded)[[:space:]]+)('||
    expressions.price||')(?=$|[.!?;]|,[[:space:]]|[[:space:]]+(?:for|in|to)\M)',
    '\1an amount','gi')) AS description
) proposed;

TABLE popup_cpi_plan ORDER BY popup_event_id;

\if :apply
DO $$
DECLARE
  target record;
  item record;
  current_revision integer;
BEGIN
  SELECT * INTO STRICT target FROM popup_cpi_target;
  current_revision:=target.revision;
  IF EXISTS (SELECT FROM popup_cpi_plan WHERE needs_wording_review) THEN
    RAISE EXCEPTION 'Some prices need a manual wording edit. Supply replacement descriptions for the flagged popup IDs.';
  END IF;
  FOR item IN SELECT * FROM popup_cpi_plan
    WHERE proposed_description IS DISTINCT FROM original_description ORDER BY popup_event_id
  LOOP
    SELECT (public.cms_write_popup_event(target.version_id,current_revision,gen_random_uuid(),
      item.popup_event_id,to_jsonb(p)||jsonb_build_object('description',item.proposed_description))->>'revision')::integer
    INTO STRICT current_revision
    FROM public.popup_events p WHERE p.version_id=target.version_id AND p.popup_event_id=item.popup_event_id;
  END LOOP;
  FOR item IN SELECT * FROM popup_cpi_plan
    WHERE existing_status IS DISTINCT FROM 'confirmed'
      OR overridden OR existing_calculation IS DISTINCT FROM calculation
    ORDER BY popup_event_id
  LOOP
    current_revision:=public.cms_set_numerical_connection(target.version_id,current_revision,
      'popup_events',item.popup_event_id,'balance_change','confirm',item.calculation);
  END LOOP;
  IF EXISTS (SELECT FROM popup_cpi_plan plan JOIN public.popup_events p USING(popup_event_id)
    WHERE p.version_id=target.version_id AND (
      p.balance_change IS DISTINCT FROM plan.balance_change OR p.description IS DISTINCT FROM plan.proposed_description
    )) THEN RAISE EXCEPTION 'Popup save did not preserve the planned wording and amount'; END IF;
  RAISE NOTICE 'Draft revision is now %',current_revision;
END $$;
COMMIT;
\else
ROLLBACK;
\endif
