BEGIN;
SET LOCAL lock_timeout = '5s';

-- Share the authoritative selection with the read-only consequence preview.
-- The playthrough still receives its current scenario only on the day stage.
CREATE FUNCTION popup_private.individual_day_scenario(r public.playthroughs)
RETURNS uuid LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT c.scenario_id
  FROM public.individual_scenario_candidates(r.version_id, r.persona_id,
    r.current_day::integer, r.current_job_id IS NOT NULL) c
  JOIN public.content_versions v ON v.version_id = r.version_id
  WHERE r.current_day BETWEEN 1 AND 30 AND r.current_day <> 2
    AND (r.current_day <> 3 OR r.employment_state->>'hiredDay' = '2')
    AND v.status = 'published' AND v.published_at IS NOT NULL
    AND NOT EXISTS (
      SELECT 1 FROM public.playthrough_expenses e
      WHERE e.playthrough_id = r.playthrough_id AND e.due_day = r.current_day
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.player_responses pr JOIN public.choices ch ON ch.choice_id = pr.choice_id
      WHERE pr.playthrough_id = r.playthrough_id AND ch.scenario_id = c.scenario_id AND pr.version_id = r.version_id
    )
  ORDER BY c.scheduled DESC, md5(r.playthrough_id::text || r.current_day::text || c.scenario_id::text)
  LIMIT 1
$$;

REVOKE ALL ON FUNCTION popup_private.individual_day_scenario(public.playthroughs)
  FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.get_consequence_scenario(p_run_id uuid, p_popup_id uuid)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT popup_private.individual_day_scenario(r)
  FROM public.playthroughs r
  WHERE r.playthrough_id = p_run_id AND r.owner_user_id = auth.uid()
    AND public.is_individual_player()
    AND r.session_id IS NULL AND r.status = 'active'
    AND r.employment_state->>'stage' = 'popup'
    AND r.employment_state->'popup'->>'id' = p_popup_id::text
    AND r.employment_state->'popup'->'endsRun' = 'false'::jsonb
$$;

REVOKE ALL ON FUNCTION public.get_consequence_scenario(uuid, uuid)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_consequence_scenario(uuid, uuid) TO authenticated;

DO $migration$
DECLARE
  target regprocedure := 'public.manage_scheduled_scenario_progression()'::regprocedure;
  body text := pg_get_functiondef(target);
  start_at integer := strpos(body, ' IF NEW.current_scenario_id IS NULL AND NEW.employment_state');
  end_at integer := strpos(body, ' RETURN NEW;' || chr(10) || 'END');
BEGIN
  IF md5(body) IS DISTINCT FROM (
    SELECT definition_hash FROM cms_private.publication_runtime_contract WHERE to_regprocedure(signature)=target
  ) OR start_at = 0 OR end_at <= start_at THEN
    RAISE EXCEPTION 'Consequence preview routing contract changed';
  END IF;
  body := replace(body, 'DECLARE selected_id uuid;' || chr(10), '');
  start_at := strpos(body, ' IF NEW.current_scenario_id IS NULL AND NEW.employment_state');
  end_at := strpos(body, ' RETURN NEW;' || chr(10) || 'END');
  EXECUTE overlay(body placing $route$ IF NEW.current_scenario_id IS NULL
   AND NEW.employment_state->>'stage'='day' AND NEW.status='active' THEN
   NEW.current_scenario_id := popup_private.individual_day_scenario(NEW);
 END IF;
$route$ from start_at for end_at - start_at);
  UPDATE cms_private.publication_runtime_contract
  SET definition_hash = md5(pg_get_functiondef(target))
  WHERE to_regprocedure(signature) = target;
END
$migration$;

NOTIFY pgrst, 'reload schema';
COMMIT;
