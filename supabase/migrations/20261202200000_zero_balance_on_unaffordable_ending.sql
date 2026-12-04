BEGIN;
SET LOCAL lock_timeout = '5s';

DO $$
DECLARE
  definition text;
  target regprocedure;
  expected_hash text;
  ending_functions constant regprocedure[] := ARRAY[
    'public.submit_scenario_decision(uuid,uuid,uuid)'::regprocedure,
    'public.submit_employment_action(uuid,uuid,integer,jsonb)'::regprocedure,
    'group_private.control_session(uuid,text)'::regprocedure
  ];
  scenario_ending constant text := 'UPDATE public.playthroughs SET status=''ended'', employment_state=';
  clothing_ending constant text := '       s:=s || ''{"stage":"ended","reason":"You could not afford the selected professional clothing. No purchase was charged."}''; r.status:=''ended'';';
  group_clothing constant text := '      if winner_option=''purchase'' and coalesce(s.shared_balance,0)<60 then return jsonb_build_object(''error'',''The group cannot afford professional clothing.''); end if;';
  group_choice constant text := '      if winning_choice.choice_id is not null then';
  group_ending constant text := $ending$
        update public.group_sessions set shared_balance=0, status='closed',
          round_state='completed', round_deadline=null where session_id=s.session_id;
        return group_private.read_session_state(p_session_id);
$ending$;
BEGIN
  FOREACH target IN ARRAY ending_functions LOOP
    SELECT definition_hash INTO expected_hash
    FROM cms_private.publication_runtime_contract
    WHERE to_regprocedure(signature) = target;
    IF FOUND AND expected_hash IS DISTINCT FROM md5(pg_get_functiondef(target)) THEN
      RAISE EXCEPTION 'Ending function differs from the reviewed CMS contract: %', target;
    END IF;
  END LOOP;

  definition := pg_get_functiondef('public.submit_scenario_decision(uuid,uuid,uuid)'::regprocedure);
  IF strpos(definition, scenario_ending) = 0 THEN
    RAISE EXCEPTION 'Individual scenario ending integration point not found';
  END IF;
  EXECUTE replace(definition, scenario_ending,
    'UPDATE public.playthroughs SET status=''ended'', current_balance=0, employment_state=');

  definition := pg_get_functiondef('public.submit_employment_action(uuid,uuid,integer,jsonb)'::regprocedure);
  IF strpos(definition, clothing_ending) = 0 THEN
    RAISE EXCEPTION 'Individual clothing ending integration point not found';
  END IF;
  EXECUTE replace(definition, clothing_ending, $clothing$
       s:=s || '{"stage":"ended","reason":"You could not afford the selected professional clothing."}';
       r.status:='ended';
       delta:=-r.current_balance;
$clothing$);

  definition := pg_get_functiondef('group_private.control_session(uuid,text)'::regprocedure);
  IF strpos(definition, group_clothing) = 0 OR strpos(definition, group_choice) = 0
    OR strpos(definition, 'coalesce(group_private.choice_balance_change(winning_choice),0)') = 0 THEN
    RAISE EXCEPTION 'Group ending integration points not found';
  END IF;
  definition := replace(definition, group_clothing,
    '      if winner_option=''purchase'' and coalesce(s.shared_balance,0)<60 then'
    || group_ending || '      end if;');
  definition := replace(definition, group_choice, group_choice || $choice$
        if s.shared_balance < winning_choice.upfront_cost
          or s.shared_balance+coalesce(group_private.choice_balance_change(winning_choice),0)<0 then
$choice$ || group_ending || '        end if;');
  EXECUTE definition;

  UPDATE cms_private.publication_runtime_contract
  SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  WHERE to_regprocedure(signature) = ANY(ending_functions);
END
$$;

COMMIT;
