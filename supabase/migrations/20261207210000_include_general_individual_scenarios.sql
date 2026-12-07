BEGIN;

CREATE OR REPLACE FUNCTION public.individual_scenario_candidates(v uuid,p uuid,d integer,employed boolean)
RETURNS TABLE(scenario_id uuid,scheduled boolean)
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT s.scenario_id,s.schedule_type='scheduled'
  FROM public.scenarios s
  LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  WHERE s.version_id=v AND (s.persona_intent=p OR s.persona_intent IS NULL)
    AND (m.scenario_id IS NULL OR (m.enabled AND m.engine='ordinary'
      AND (NOT (m.requires_employment OR popup_private.job_only_card(m.library_key)) OR employed IS TRUE)))
    AND ((s.schedule_type='scheduled' AND s.default_day=d)
      OR (s.schedule_type='non_scheduled' AND m.library_key IS DISTINCT FROM 'D005'))
$$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash=md5(pg_get_functiondef(signature::regprocedure))
WHERE signature='public.individual_scenario_candidates(uuid,uuid,integer,boolean)';

DO $migration$
BEGIN
  EXECUTE replace(
    pg_get_functiondef('cms_private.publication_rule(text)'::regprocedure),
    'General/unassigned scenarios, missing library metadata or employment gating exclude optional content.',
    'Scheduling, library availability or employment gating can exclude optional content.'
  );
END $migration$;

COMMIT;
