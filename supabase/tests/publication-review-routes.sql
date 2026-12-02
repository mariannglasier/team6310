-- Run as postgres on a local CMS database with a content edition and the
-- review route reuse migration installed.
\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
 edition uuid;
 snapshot jsonb;
BEGIN
 SELECT version_id INTO STRICT edition
 FROM public.content_versions
 WHERE status = 'published'
   AND EXISTS (SELECT 1 FROM public.personas p WHERE p.version_id = content_versions.version_id)
 ORDER BY version_number DESC LIMIT 1;

 snapshot := cms_private.publication_route_snapshot(edition);
 ASSERT snapshot <> '{}'::jsonb, 'Fixture must have households';
 ASSERT NOT EXISTS (
  WITH previous AS MATERIALIZED (
   SELECT p.persona_id, h, r.*
   FROM public.personas p
   CROSS JOIN (VALUES (2), (3)) branches(h)
   CROSS JOIN LATERAL cms_private.publication_route(edition, p.persona_id, h) r
   WHERE p.version_id = edition
  ), reused AS MATERIALIZED (
   SELECT p.key::uuid AS persona_id, h, r.*
   FROM jsonb_each(snapshot) p
   CROSS JOIN (VALUES (2), (3)) branches(h)
   CROSS JOIN LATERAL jsonb_to_recordset(p.value)
    AS r(day integer, candidates uuid[], scheduled boolean)
   WHERE r.day <> 3 OR h = 2
  )
  (TABLE previous EXCEPT ALL TABLE reused)
  UNION ALL
  (TABLE reused EXCEPT ALL TABLE previous)
 ), 'Day 3 branching must preserve the full daily schedule for both hire dates';

 ASSERT NOT EXISTS (
  WITH previous AS MATERIALIZED (SELECT * FROM cms_private.publication_events(edition)),
       reused AS MATERIALIZED (SELECT * FROM cms_private.publication_events(edition, snapshot))
  (TABLE previous EXCEPT ALL TABLE reused)
  UNION ALL
  (TABLE reused EXCEPT ALL TABLE previous)
 ), 'Events must preserve their day, household, hiring path and context';

 ASSERT NOT has_function_privilege('authenticated', 'cms_private.publication_route_snapshot(uuid)', 'EXECUTE');
 ASSERT NOT has_function_privilege('authenticated', 'cms_private.publication_events(uuid,jsonb)', 'EXECUTE');
END $test$;

ROLLBACK;
