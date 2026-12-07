BEGIN;
DO $test$
DECLARE
  staff uuid;
  draft uuid;
  choice uuid;
  scenario uuid;
  preview jsonb;
  saved jsonb;
BEGIN
  SELECT user_id INTO STRICT staff FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1;
  PERFORM set_config('request.jwt.claims',jsonb_build_object('role','authenticated','sub',staff)::text,true);
  draft := public.cms_create_draft((cms_private.publication_heads()->>'individual')::uuid,
    'Choice CPI test',gen_random_uuid());
  SELECT choice_id,scenario_id INTO STRICT choice,scenario FROM public.choices
  WHERE version_id=draft ORDER BY choice_id LIMIT 1;
  UPDATE public.scenario_library_metadata SET library_key='D005'
  WHERE version_id=draft AND scenario_id=scenario;
  UPDATE public.choices SET balance_change=-32,upfront_cost=12 WHERE choice_id=choice;
  preview := public.cms_backfill_choice_cpi(draft,0,false);
  ASSERT jsonb_array_length(preview->'fields')>=2;
  ASSERT NOT EXISTS (SELECT FROM cms_private.numerical_associations WHERE version_id=draft AND row_id=choice);
  saved := public.cms_backfill_choice_cpi(draft,0,true);
  ASSERT (saved->>'connected')::integer>=2;
  ASSERT (SELECT balance_change=-32 AND upfront_cost=12 FROM public.choices WHERE choice_id=choice);
  ASSERT (SELECT count(*)=2 FROM cms_private.numerical_associations
    WHERE version_id=draft AND row_id=choice AND status='confirmed' AND definition->>'kind'='general-cpi');
  ASSERT (public.cms_backfill_choice_cpi(draft,(saved->>'revision')::integer,true)->>'connected')::integer=0;
  PERFORM set_config('request.jwt.claims','{"role":"anon"}',true);
  BEGIN
    PERFORM public.cms_backfill_choice_cpi(draft,(saved->>'revision')::integer,true);
    RAISE EXCEPTION 'Anonymous CPI backfill succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $test$;
ROLLBACK;
