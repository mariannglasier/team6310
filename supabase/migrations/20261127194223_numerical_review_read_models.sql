BEGIN;

CREATE FUNCTION public.cms_numerical_overview(p_version uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN (
   WITH objects AS (
     SELECT 'choices' AS kind,c.choice_id AS id,s.title AS parent,c.choice_text AS title,p.name AS persona,
       ARRAY['balance_change','upfront_cost'] AS columns
     FROM public.choices c JOIN public.scenarios s USING (version_id,scenario_id)
     LEFT JOIN public.personas p ON p.version_id=s.version_id AND p.persona_id=s.persona_intent
     WHERE c.version_id=p_version
     UNION ALL
     SELECT 'persona_expenses',e.expense_id,p.name,e.name,NULL,ARRAY['amount','late_fee_amount']
     FROM public.persona_expenses e JOIN public.personas p USING(version_id,persona_id) WHERE e.version_id=p_version
     UNION ALL
     SELECT 'jobs',job_id,NULL,title,NULL,ARRAY['median_hourly_wage'] FROM public.jobs WHERE version_id=p_version
     UNION ALL
     SELECT 'scenario_edition_prices',version_id,NULL,'Interview clothing',NULL,ARRAY['clothing_cost']
     FROM public.scenario_edition_prices WHERE version_id=p_version
     UNION ALL
     SELECT a.table_name,a.row_id,NULL,coalesce(max(coalesce(a.context->>'title',a.context->>'name',a.context->>'choice_text')),
         'Unavailable item'),NULL,array_agg(a.column_name ORDER BY a.column_name)
     FROM cms_private.numerical_associations a
     WHERE a.version_id=p_version AND a.status='missing'
     GROUP BY a.table_name,a.row_id
   ), grouped AS (
     SELECT x.kind,x.id,x.parent,x.title,x.persona,
       jsonb_agg(jsonb_build_object('column',d.column_name,'status',a.status,
         'overridden',coalesce(a.overridden,false),'available',jsonb_array_length(menu.options)>0,
         'needs_review',a.association_id IS NOT NULL AND NOT EXISTS (
           SELECT 1 FROM jsonb_array_elements(menu.options) o WHERE o->'definition'=a.definition))
         ORDER BY d.position) AS fields
     FROM objects x CROSS JOIN LATERAL unnest(x.columns) WITH ORDINALITY d(column_name,position)
     LEFT JOIN cms_private.numerical_associations a
       ON a.version_id=p_version AND a.table_name=x.kind AND a.row_id=x.id AND a.column_name=d.column_name
     CROSS JOIN LATERAL (SELECT cms_private.staff_calculations(p_version,x.kind,x.id,d.column_name) AS options OFFSET 0) menu
     GROUP BY x.kind,x.id,x.parent,x.title,x.persona
   )
   SELECT coalesce(jsonb_agg(to_jsonb(grouped) ORDER BY lower(coalesce(parent,'')),lower(title),id),'[]')
   FROM grouped
 );
END $$;

CREATE FUNCTION public.cms_numerical_field_review(p_version uuid,p_table text,p_row uuid,p_column text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE result jsonb; destination jsonb; reason text; audit jsonb; applied jsonb; calculated jsonb;
BEGIN
 PERFORM cms_private.require_staff();
 result:=public.cms_numerical_field(p_version,p_table,p_row,p_column);
 IF (result->>'exists')::boolean AND jsonb_array_length(result->'calculations')=0 THEN
   destination:=cms_private.content_row(p_version,p_table,p_row);
   IF p_table='choices' THEN
     IF EXISTS (
       SELECT 1 FROM public.scenarios s LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
       WHERE s.version_id=p_version AND s.scenario_id=(destination->>'scenario_id')::uuid
         AND (m.library_key='D005' OR s.title='Time to file taxes')
     ) THEN reason:='Tax calculations require separate approval.';
     ELSIF coalesce(destination->>'choice_text','') ~ '\$[[:space:]]*[0-9]'
        OR coalesce(destination->>'response_text','') ~ '\$[[:space:]]*[0-9]' THEN
       reason:='The saved choice or response names a fixed dollar amount. Automatic updates require wording that remains accurate when the value changes.';
     END IF;
   ELSIF p_table='jobs' THEN
     reason:='Occupational wage calculations require a saved metropolitan area, occupation code, and hourly wage.';
   END IF;
 END IF;
 SELECT coalesce(jsonb_agg(entry ORDER BY event_id DESC),'[]') INTO audit FROM (
   SELECT e.event_id,jsonb_build_object(
     'event_id',e.event_id,'recorded_at',e.recorded_at,'actor',coalesce(u.email,e.actor::text),
     'status',e.after_state->>'status','overridden',(e.after_state->>'overridden')::boolean,
     'action',CASE
       WHEN e.before_state IS NULL AND w.source_version IS NOT NULL AND EXISTS (
         SELECT 1 FROM cms_private.numerical_associations prior
         WHERE prior.version_id=w.source_version AND prior.association_id=a.association_id
       ) THEN 'Connection copied into draft'
       WHEN e.before_state IS NULL THEN 'Calculation connected'
       WHEN e.before_state->>'status' IS DISTINCT FROM e.after_state->>'status' AND e.after_state->>'status'='missing' THEN 'Destination removed'
       WHEN e.before_state->>'status' IS DISTINCT FROM e.after_state->>'status' AND e.after_state->>'status'='ambiguous' THEN 'Connection marked for review'
       WHEN e.before_state->>'status' IS DISTINCT FROM e.after_state->>'status' AND e.after_state->>'status'='paused' THEN 'Connection paused'
       WHEN e.before_state->>'status'='paused' AND e.after_state->>'status'='confirmed' THEN 'Connection unpaused'
       WHEN e.before_state->>'status'='ambiguous' AND e.after_state->>'status'='confirmed' THEN 'Connection reconfirmed'
       WHEN e.before_state->>'overridden'='false' AND e.after_state->>'overridden'='true' THEN 'Manual override recorded'
       WHEN e.before_state->>'overridden'='true' AND e.after_state->>'overridden'='false' THEN 'Manual override cleared'
       WHEN e.before_state->'definition' IS DISTINCT FROM e.after_state->'definition' THEN 'Calculation changed'
       WHEN e.before_state->'tax_copy_approved' IS DISTINCT FROM e.after_state->'tax_copy_approved' THEN 'Copy approval changed'
       WHEN e.before_state->'context' IS DISTINCT FROM e.after_state->'context' THEN 'Connection context updated'
       ELSE 'Connection details updated'
     END) AS entry
   FROM cms_private.numerical_associations a
   JOIN cms_private.association_events e USING(version_id,association_id)
   LEFT JOIN cms_private.workspaces w USING(version_id)
   LEFT JOIN auth.users u ON u.id=e.actor
   WHERE a.version_id=p_version AND a.table_name=p_table AND a.row_id=p_row AND a.column_name=p_column
   ORDER BY e.event_id DESC LIMIT 10
 ) recent;
 SELECT coalesce(jsonb_agg(change || jsonb_build_object('simulated',EXISTS(
   SELECT 1 FROM cms_private.numerical_operations op WHERE op.result_version=(change->>'version_id')::uuid
     AND op.result->>'status'='fixture')) ORDER BY position),'[]') INTO applied
 FROM jsonb_array_elements(result->'history') WITH ORDINALITY changes(change,position);
 calculated:=result->'observation';
 IF jsonb_typeof(calculated)='object' THEN
   calculated:=calculated||jsonb_build_object('simulated',EXISTS(
     SELECT 1 FROM cms_private.numerical_operations op
     WHERE op.committed_at=(calculated->>'recorded_at')::timestamptz AND op.result->>'status'='fixture'));
 END IF;
 RETURN result || jsonb_build_object('unavailable_reason',reason,'events',audit,'history',applied,'observation',calculated);
END $$;

REVOKE ALL ON FUNCTION public.cms_numerical_overview(uuid),
 public.cms_numerical_field_review(uuid,text,uuid,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_numerical_overview(uuid),
 public.cms_numerical_field_review(uuid,text,uuid,text) TO authenticated;

NOTIFY pgrst,'reload schema';
COMMIT;
