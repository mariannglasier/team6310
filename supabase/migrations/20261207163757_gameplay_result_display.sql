BEGIN;

ALTER TABLE group_private.bill_occurrences ADD COLUMN payment_balance_after numeric;

-- Record the balance at the moment of payment for saved receipts.
DO $migration$
DECLARE
  definition text := pg_get_functiondef(
    'group_private.control_bill(uuid,uuid,integer,text)'::regprocedure
  );
  anchor constant text := 'set paid_day = s.current_question_number, cac_assistance_used = assistance_used';
BEGIN
  IF strpos(definition, anchor) = 0 THEN
    RAISE EXCEPTION 'Group bill payment definition has changed';
  END IF;
  EXECUTE replace(definition, anchor, anchor || ', payment_balance_after = s.shared_balance');
END;
$migration$;

-- The same edition-pinned scenario link provides bill descriptions in both modes.
DO $migration$
DECLARE
  definition text := pg_get_functiondef(
    'group_private.bill_snapshot(public.group_sessions)'::regprocedure
  );
  active_anchor constant text := $anchor$'principal', b.principal, 'lateFee', b.late_fee,$anchor$;
  receipt_anchor constant text := $anchor$'cacAssistanceUsed', b.cac_assistance_used,$anchor$;
  snapshot_anchor constant text := $anchor$'cacAssistanceBalance', s.cac_assistance_balance,$anchor$;
BEGIN
  IF strpos(definition, active_anchor) = 0 OR strpos(definition, receipt_anchor) = 0
    OR strpos(definition, snapshot_anchor) = 0 THEN
    RAISE EXCEPTION 'Group bill snapshot definition has changed';
  END IF;
  definition := replace(definition, active_anchor, active_anchor || $sql$
    'description', (
      SELECT q.description
      FROM public.scenario_bill_links l
      JOIN public.scenarios q USING (scenario_id, version_id)
      WHERE l.version_id = s.version_id AND l.expense_id = b.expense_id
      ORDER BY q.scenario_id LIMIT 1
    ),
  $sql$);
  definition := replace(definition, receipt_anchor, receipt_anchor ||
    ' ''balanceAfter'', b.payment_balance_after,');
  definition := replace(definition, snapshot_anchor, snapshot_anchor || $sql$
    'employmentJobTitle', (
      SELECT j.title FROM public.jobs j
      WHERE j.job_id = s.selected_job_id AND j.version_id = s.version_id
    ),
  $sql$);
  EXECUTE definition;
END;
$migration$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
WHERE signature IN (
  'group_private.bill_snapshot(public.group_sessions)',
  'group_private.control_bill(uuid,uuid,integer,text)'
);

CREATE FUNCTION public.get_result_history(p_id uuid, p_group boolean)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  viewer uuid := auth.uid();
  run public.playthroughs%ROWTYPE;
  group_run public.group_sessions%ROWTYPE;
  average_balance numeric;
  comparisons jsonb := '[]'::jsonb;
BEGIN
  IF p_group IS TRUE THEN
    SELECT s.* INTO group_run
    FROM public.group_sessions s
    WHERE s.session_id = p_id AND s.round_state = 'completed'
      AND (s.host_user_id = viewer OR EXISTS (
        SELECT 1 FROM public.group_participants p
        WHERE p.session_id = s.session_id AND p.user_id = viewer
      ));
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Result is unavailable' USING ERRCODE = '42501';
    END IF;

    SELECT CASE WHEN count(DISTINCT s.host_user_id) >= 5
      THEN round(avg(s.shared_balance), 2) END INTO average_balance
    FROM public.group_sessions s
    WHERE s.session_id <> p_id AND s.round_state = 'completed'
      AND s.current_question_number = 30 AND s.ended_by_host IS NOT TRUE
      AND s.shared_balance IS NOT NULL AND s.version_id = group_run.version_id
      AND s.selected_persona_id = group_run.selected_persona_id
      AND s.cac_support_enabled IS NOT DISTINCT FROM group_run.cac_support_enabled;

    WITH own_votes AS (
      SELECT v.scenario_id, v.choice_id, count(*) AS votes
      FROM public.group_votes v WHERE v.session_id = p_id
      GROUP BY v.scenario_id, v.choice_id
    ), featured AS (
      SELECT DISTINCT ON (q.category_id) q.category_id, q.scenario_id,
        q.description AS question, c.choice_text AS answer
      FROM public.group_session_questions sq
      JOIN public.scenarios q ON q.scenario_id = sq.scenario_id AND q.version_id = group_run.version_id
      JOIN own_votes v ON v.scenario_id = q.scenario_id
      JOIN public.choices c ON c.choice_id = v.choice_id AND c.version_id = group_run.version_id
      WHERE sq.session_id = p_id AND q.category_id IS NOT NULL
      ORDER BY q.category_id, sq.position, v.votes DESC, v.choice_id
    ), peer_votes AS (
      SELECT v.scenario_id, v.choice_id, s.host_user_id
      FROM public.group_votes v
      JOIN public.group_sessions s ON s.session_id = v.session_id
      JOIN featured f ON f.scenario_id = v.scenario_id
      JOIN public.choices c ON c.choice_id = v.choice_id AND c.version_id = s.version_id
        AND c.scenario_id = v.scenario_id
      WHERE s.session_id <> p_id AND s.round_state = 'completed'
        AND s.version_id = group_run.version_id AND s.selected_persona_id = group_run.selected_persona_id
        AND s.cac_support_enabled IS NOT DISTINCT FROM group_run.cac_support_enabled
        AND (c.requires_cac IS NOT TRUE OR group_run.cac_support_enabled IS TRUE)
    ), totals AS (
      SELECT scenario_id, count(*) AS responses
      FROM peer_votes GROUP BY scenario_id HAVING count(DISTINCT host_user_id) >= 5
    ), counts AS (
      SELECT scenario_id, choice_id, count(*) AS votes FROM peer_votes
      GROUP BY scenario_id, choice_id
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object(
      'category', cat.name, 'question', f.question, 'answer', f.answer,
      'responses', t.responses,
      'options', CASE WHEN t.responses IS NULL THEN '[]'::jsonb ELSE (
        SELECT jsonb_agg(jsonb_build_object(
          'id', c.choice_id, 'label', c.choice_text,
          'percent', round(100.0 * coalesce(n.votes, 0) / t.responses)
        ) ORDER BY c.choice_id)
        FROM public.choices c
        LEFT JOIN counts n ON n.scenario_id = c.scenario_id AND n.choice_id = c.choice_id
        WHERE c.scenario_id = f.scenario_id AND c.version_id = group_run.version_id
          AND (c.requires_cac IS NOT TRUE OR group_run.cac_support_enabled IS TRUE)
      ) END
    ) ORDER BY cat.name, f.category_id), '[]'::jsonb) INTO comparisons
    FROM featured f JOIN public.categories cat USING (category_id)
    LEFT JOIN totals t USING (scenario_id);
  ELSE
    SELECT p.* INTO run
    FROM public.playthroughs p
    WHERE p.playthrough_id = p_id AND p.owner_user_id = viewer
      AND p.session_id IS NULL AND p.status IN ('completed', 'ended');
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Result is unavailable' USING ERRCODE = '42501';
    END IF;

    SELECT CASE WHEN count(DISTINCT p.owner_user_id) >= 5
      THEN round(avg(p.current_balance), 2) END INTO average_balance
    FROM public.playthroughs p
    WHERE p.owner_user_id <> viewer AND p.session_id IS NULL AND p.status = 'completed'
      AND p.current_day = 30 AND p.current_balance IS NOT NULL
      AND p.version_id = run.version_id AND p.persona_id = run.persona_id
      AND p.cac_support_enabledabled IS NOT DISTINCT FROM run.cac_support_enabledabled;
  END IF;

  RETURN jsonb_build_object('averageBalance', average_balance, 'comparisons', comparisons);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_result_history(uuid, boolean) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_result_history(uuid, boolean) TO authenticated;

COMMIT;
