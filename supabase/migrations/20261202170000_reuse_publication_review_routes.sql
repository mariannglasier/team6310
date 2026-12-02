-- Forward fix for both the migration chain and the existing-database CMS installer.
BEGIN;
SET LOCAL lock_timeout = '5s';

-- Day 1 and Days 4–30 are identical for both hire dates. The Day 2 hire
-- route also includes Day 3 when no bill occupies it.
CREATE FUNCTION cms_private.publication_route_snapshot(p_version uuid)
RETURNS jsonb
LANGUAGE sql STABLE SET search_path = '' AS $$
 SELECT coalesce(jsonb_object_agg(persona_id, days), '{}'::jsonb)
 FROM (
  SELECT p.persona_id, jsonb_agg(to_jsonb(r) ORDER BY r.day) AS days
  FROM public.personas p
  CROSS JOIN LATERAL cms_private.publication_route(p_version, p.persona_id, 2) r
  WHERE p.version_id = p_version
  GROUP BY p.persona_id
 ) routes
$$;
REVOKE ALL ON FUNCTION cms_private.publication_route_snapshot(uuid)
 FROM PUBLIC, anon, authenticated, service_role;

DO $migration$
DECLARE
 definition text;
 old_event_source constant text := $old$ CROSS JOIN LATERAL cms_private.publication_route(v,p.persona_id,h) r CROSS JOIN LATERAL unnest(r.candidates) sid WHERE p.version_id=v$old$;
 new_event_source constant text := $new$ CROSS JOIN LATERAL jsonb_to_recordset(p_routes->p.persona_id::text)
  AS r(day integer, candidates uuid[], scheduled boolean)
 CROSS JOIN LATERAL unnest(r.candidates) sid
 WHERE p.version_id=v AND (r.day<>3 OR h=2)$new$;
 event_call constant text := 'cms_private.publication_events(p_version)';
 route_call constant text := 'cms_private.publication_route(p_version,p.persona_id,h)';
 route_source constant text := 'jsonb_to_recordset(household_route) AS r(day integer, candidates uuid[], scheduled boolean)';
BEGIN
 -- Retain the installed employment and bill event queries verbatim.
 definition := pg_get_functiondef('cms_private.publication_events(uuid)'::regprocedure);
 IF strpos(definition, old_event_source) = 0 THEN
  RAISE EXCEPTION 'Unexpected CMS publication event definition';
 END IF;
 definition := replace(definition, 'publication_events(v uuid)', 'publication_events(v uuid, p_routes jsonb)');
 EXECUTE replace(definition, old_event_source, new_event_source);

 -- Retain the installed validator rules, including hosted-only corrections.
 definition := pg_get_functiondef('cms_private.content_preflight(uuid)'::regprocedure);
 IF strpos(definition, E'\nDECLARE\n') = 0
 OR strpos(definition, ' SELECT coalesce(array_agg(DISTINCT scenario_id)') = 0
 OR strpos(definition, '   needed:=0; pool:=''{}'';') = 0
 OR (length(definition)-length(replace(definition, event_call, '')))/length(event_call) <> 3
 OR (length(definition)-length(replace(definition, route_call, '')))/length(route_call) <> 4 THEN
  RAISE EXCEPTION 'Unexpected CMS publication preflight definition';
 END IF;
 definition := replace(definition, E'\nDECLARE\n', E'\nDECLARE\n route_snapshot jsonb; event_snapshot jsonb; household_route jsonb;\n');
 -- Initialize just before the existing active-event query.
 definition := replace(definition,
  $old$ SELECT coalesce(array_agg(DISTINCT scenario_id),'{}'::uuid[]) INTO active FROM cms_private.publication_events(p_version);$old$,
  $new$ route_snapshot := cms_private.publication_route_snapshot(p_version);
 SELECT coalesce(jsonb_agg(to_jsonb(review_event)), '[]'::jsonb) INTO event_snapshot
 FROM cms_private.publication_events(p_version, route_snapshot) review_event;
 SELECT coalesce(array_agg(DISTINCT scenario_id),'{}'::uuid[]) INTO active FROM cms_private.publication_events(p_version);$new$);
 definition := replace(definition, event_call,
  'jsonb_to_recordset(event_snapshot) AS event(scenario_id uuid, persona_id uuid, day integer, hired_day integer, context text)');
 definition := replace(definition, '   needed:=0; pool:=''{}'';',
  $new$   SELECT coalesce(jsonb_agg(to_jsonb(r) ORDER BY r.day), '[]'::jsonb) INTO household_route
   FROM jsonb_to_recordset(route_snapshot->p.persona_id::text)
    AS r(day integer, candidates uuid[], scheduled boolean)
   WHERE r.day<>3 OR h=2;$new$);
 definition := replace(definition, route_call || ' r', route_source);
 definition := replace(definition, route_call, route_source);
 IF strpos(definition, 'route_snapshot :=') = 0 THEN
  RAISE EXCEPTION 'CMS review schedule initialization was not installed';
 END IF;
 EXECUTE definition;
END $migration$;

REVOKE ALL ON FUNCTION cms_private.publication_events(uuid,jsonb)
 FROM PUBLIC, anon, authenticated, service_role;
COMMIT;
