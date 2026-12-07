BEGIN;

CREATE FUNCTION public.cms_backfill_choice_cpi(p_version uuid,p_revision integer,p_apply boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE
  plan jsonb;
  item record;
  current_revision integer;
  connected integer := 0;
BEGIN
  PERFORM cms_private.require_staff();
  IF p_apply IS TRUE THEN
    PERFORM FROM cms_private.workspaces w WHERE w.version_id=p_version FOR UPDATE;
  END IF;
  SELECT w.revision INTO current_revision
  FROM cms_private.workspaces w JOIN public.content_versions v USING(version_id)
  WHERE w.version_id=p_version AND v.status='draft' AND v.published_at IS NULL AND v.cms_managed;
  IF current_revision IS NULL OR current_revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed or is unavailable. Reload it before running the CPI backfill.' USING ERRCODE='40001';
  END IF;

  WITH
-- These are the closest applicable series in the current CMS menu. Use
-- explicit choice matches below where prices on one card cover different goods.
card_series(library_key, cpi) AS (VALUES
  ('D006','SEHA'),('D007','SEHF01'),('D008','SEHG'),('D009','SEED'),
  ('D010','SEEE'),('D011','SA0'),('D012','SAM'),('D013','SAS'),
  ('D014','SEFV'),('D015','SAS'),('D018','SEHF'),('D019','SEHA'),
  ('D020','SAM'),('D022','SAM'),('D023','SAE'),('D024','SA0'),
  ('D025','SAS'),('D026','SA0'),('D028','SAS'),('D029','SAM'),
  ('D030','SAE'),('D031','SAS'),('D032','SEHA'),('D034','SA0'),
  ('D035','SAF11'),('D036','SAF11'),('D037','SA0'),('D038','SAS'),
  ('D039','SA0'),('D040','SAA'),('D042','SAE'),('D043','SA0'),('D045','SAA'),
  ('D047','SEGE'),('D049','SAS'),('D050','SEGE'),('D051','SAE'),('D052','SA0'),
  ('D053','SAF11'),('D054','SAA'),('D056','SA0'),('D057','SA0'),
  ('D058','SEGE'),('D059','SEFV'),('D060','SAF11')
),
choice_series(library_key, choice_text, cpi) AS (VALUES
  ('D021','Pay for the repair','SAS'),
  ('D021','Leave the car parked and use MARTA','SA0'),
  ('D021','Use MARTA this month with a 30-day pass','SA0'),
  ('D027','Buy the standard replacement','SAM'),
  ('D027','Buy the basic replacement','SAM'),
  ('D027','Buy replacement work shoes','SAA'),
  ('D027','Repair your current work shoes','SAA'),
  ('D033','Buy the same model','SA0'),
  ('D033','Buy a cheaper model','SA0'),
  ('D033','Buy the replacement','SA0'),
  ('D033','Pay for the repair','SAS'),
  ('D037','Pay for the direct ride','SAS'),
  ('D041','Buy the prepared meal','SEFV'),
  ('D041','Buy ingredients and cook','SAF11'),
  ('D044','Pay for a direct ride','SAS'),
  ('D044','Take the transit route','SA0'),
  ('D046','Buy ingredients and pack lunches','SAF11'),
  ('D046','Buy the workday lunches','SEFV'),
  ('D046','Get lunch out with your coworkers','SEFV'),
  ('D048','Buy the prepared meal allocation','SEFV'),
  ('D048','Buy ingredients and prepare the meals','SAF11')
),
candidates AS (
  SELECT c.version_id,c.choice_id,s.title,m.library_key,c.choice_text,c.response_text,
    field.column_name,field.amount,coalesce(specific.cpi,card.cpi,'SA0') AS cpi,
    copy.check_copy,
    a.status AS existing_status,coalesce(a.overridden,false) AS overridden,
    existing.calculation AS existing_calculation
  FROM public.choices c
  JOIN public.scenarios s USING (version_id,scenario_id)
  LEFT JOIN public.scenario_library_metadata m USING (version_id,scenario_id)
  LEFT JOIN card_series card USING (library_key)
  LEFT JOIN choice_series specific ON specific.library_key=m.library_key
    AND specific.choice_text=c.choice_text
  CROSS JOIN LATERAL (VALUES ('balance_change',c.balance_change),('upfront_cost',c.upfront_cost))
    field(column_name,amount)
  CROSS JOIN LATERAL (SELECT concat_ws(' ',c.choice_text,c.response_text)
    ~* '(\$[[:space:]]*[0-9]|\mUSD[[:space:]]*[0-9]|[0-9][[:space:]]+(USD|dollars?)\M)'
    AS check_copy) copy
  LEFT JOIN cms_private.numerical_associations a ON a.version_id=c.version_id
    AND a.table_name='choices' AND a.row_id=c.choice_id AND a.column_name=field.column_name
  LEFT JOIN LATERAL (
    SELECT option->>'key' AS calculation
    FROM jsonb_array_elements(cms_private.general_cpi_options()) option
    WHERE option->'definition'=a.definition
  ) existing ON true
  WHERE c.version_id=p_version AND (field.amount<>0 OR
    (field.column_name='balance_change' AND c.upfront_cost=0 AND copy.check_copy))
),
selections AS (
  SELECT *, coalesce(existing_calculation,
    CASE WHEN cpi='SA0' THEN 'general-cpi' ELSE 'general-cpi-'||cpi END) AS calculation
  FROM candidates
),
classified AS (
SELECT *, CASE
  WHEN existing_status='confirmed' AND NOT overridden AND existing_calculation IS NOT NULL
    THEN 'Already connected'
  WHEN NOT EXISTS (SELECT FROM jsonb_array_elements(
    cms_private.staff_calculations(version_id,'choices',choice_id,column_name)) option
    WHERE option->>'key'=calculation) THEN 'Calculation unavailable'
  ELSE 'Connect'
END AS action
  FROM selections
  )
  SELECT coalesce(jsonb_agg(to_jsonb(classified) ORDER BY library_key,title,choice_text,column_name),'[]')
  INTO plan FROM classified;

  IF p_apply IS TRUE THEN
    IF EXISTS (SELECT FROM jsonb_array_elements(plan) field WHERE field->>'action'='Calculation unavailable') THEN
      RAISE EXCEPTION 'A priced choice cannot be connected. Check the preview and installed CPI migrations.';
    END IF;
    FOR item IN SELECT * FROM jsonb_to_recordset(plan)
      AS field(choice_id uuid,column_name text,calculation text,action text)
      WHERE action='Connect' ORDER BY choice_id,column_name
    LOOP
      current_revision := public.cms_set_numerical_connection(p_version,current_revision,
        'choices',item.choice_id,item.column_name,'confirm',item.calculation);
      connected := connected+1;
    END LOOP;
    IF EXISTS (
      SELECT FROM jsonb_to_recordset(plan) p(choice_id uuid,column_name text,amount numeric)
      JOIN public.choices c USING(choice_id)
      WHERE c.version_id=p_version AND (to_jsonb(c)->>p.column_name)::numeric IS DISTINCT FROM p.amount
    ) THEN RAISE EXCEPTION 'CPI setup changed a saved amount'; END IF;
  END IF;
  RETURN jsonb_build_object('revision',current_revision,'connected',connected,'fields',plan);
END $$;

REVOKE ALL ON FUNCTION public.cms_backfill_choice_cpi(uuid,integer,boolean) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_backfill_choice_cpi(uuid,integer,boolean) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
