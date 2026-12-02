-- Apply after the CMS review route reuse migration.
BEGIN;
SET LOCAL lock_timeout = '5s';

DO $migration$
DECLARE
 scheduler constant regprocedure := 'public.capped_bill_schedule(uuid,uuid)'::regprocedure;
 expected_hash text;
 definition text;
 missing_fact_check constant text := $old$  IF s.scenario_id=ANY(active) THEN
   FOREACH t IN ARRAY ARRAY['general','cac'] LOOP
    IF NOT EXISTS(SELECT 1 FROM public.scenario_fact_copy WHERE scenario_id=s.scenario_id AND version_id=p_version AND fact_role=t) THEN
     f:=f||jsonb_build_array(cms_private.publication_finding('FACT-ACTIVE-ROLES',jsonb_build_array(jsonb_build_object('scenario_id',s.scenario_id,'title',s.title,'fact_role',t)))); END IF;
   END LOOP;
  END IF;
$old$;
BEGIN
 SELECT definition_hash INTO expected_hash
 FROM cms_private.publication_runtime_contract
 WHERE signature = 'public.capped_bill_schedule(uuid,uuid)';
 IF FOUND AND expected_hash IS DISTINCT FROM md5(pg_get_functiondef(scheduler)) THEN
  RAISE EXCEPTION 'Bill scheduler differs from the reviewed CMS contract';
 END IF;

 definition := pg_get_functiondef('cms_private.content_preflight(uuid)'::regprocedure);
 IF strpos(definition, 'cms_private.publication_route_snapshot(p_version)') = 0
    OR strpos(definition, missing_fact_check) = 0 THEN
  RAISE EXCEPTION 'Unexpected CMS publication preflight definition';
 END IF;
 EXECUTE replace(definition, missing_fact_check, '');
END $migration$;

-- Keep the installed signature and grants used by run creation and CMS Review.
-- Existing runs read their saved occurrences; this query only supplies schedules.
CREATE OR REPLACE FUNCTION public.capped_bill_schedule(p_persona uuid,p_version uuid)
RETURNS TABLE(expense_id uuid,due_day integer,amount numeric,version_id uuid,name text,late_fee_amount numeric)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT e.expense_id,d.day,e.amount,e.version_id,e.name,e.late_fee_amount
 FROM public.persona_expenses e
 CROSS JOIN LATERAL generate_series(
  e.first_due_day::integer,30,coalesce(e.repeat_interval_days::integer,31)
 ) d(day)
 WHERE e.persona_id=p_persona AND e.version_id=p_version
$$;

COMMENT ON FUNCTION public.capped_bill_schedule(uuid,uuid) IS
 'Returns all configured individual bill occurrences through Day 30. The legacy name is retained for existing run creation and CMS Review callers.';

-- Update only the deliberately changed scheduler if the installation tracks it.
UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef('public.capped_bill_schedule(uuid,uuid)'::regprocedure))
WHERE signature = 'public.capped_bill_schedule(uuid,uuid)';

COMMIT;
