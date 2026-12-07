\set ON_ERROR_STOP on
\if :{?apply}
\else
  \set apply false
\endif

-- Run with psql -v draft_id=... -v revision=... -v staff_id=...
-- Add -v apply=true to save the connections in that draft.
BEGIN;
SELECT set_config('request.jwt.claims',
  jsonb_build_object('role','authenticated','sub',:'staff_id'::uuid,'is_anonymous',false)::text,true);

SELECT public.cms_backfill_choice_cpi(:'draft_id'::uuid,:'revision'::integer,:apply::boolean) AS result
\gset

SELECT library_key,title,choice_id,choice_text,column_name,amount,calculation,action,check_copy
FROM jsonb_to_recordset(:'result'::jsonb->'fields') AS field(
  library_key text,title text,choice_id uuid,choice_text text,column_name text,amount numeric,
  calculation text,action text,check_copy boolean
);
SELECT :'result'::jsonb->>'revision' AS revision,:'result'::jsonb->>'connected' AS connected;

\if :apply
COMMIT;
\else
ROLLBACK;
\endif
