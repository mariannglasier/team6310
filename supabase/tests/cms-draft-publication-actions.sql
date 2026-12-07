-- Local regression. All draft and activation changes roll back.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE active LIMIT 1),true);
SELECT set_config('request.jwt.claim.role','authenticated',true);
DO $$
DECLARE
 initial_live uuid := public.get_live_content_version();
 empty_draft uuid;
 draft uuid;
 request uuid := gen_random_uuid();
 publication_request uuid := gen_random_uuid();
 report jsonb;
 result jsonb;
BEGIN
 empty_draft := public.cms_create_draft(NULL,'Empty draft test',request);
 ASSERT public.cms_create_draft(NULL,'Empty draft test',request)=empty_draft;
 ASSERT public.cms_read_draft(empty_draft)->'workspace'->>'source_version' IS NULL;
 ASSERT NOT EXISTS (SELECT FROM public.personas WHERE version_id=empty_draft);
 ASSERT NOT EXISTS (SELECT FROM public.jobs WHERE version_id=empty_draft);
 ASSERT NOT EXISTS (SELECT FROM public.scenarios WHERE version_id=empty_draft);
 ASSERT NOT EXISTS (SELECT FROM public.popup_events WHERE version_id=empty_draft);
 ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id=empty_draft)
  = (SELECT count(*) FROM cms_private.cac_facts(NULL));
 report := public.cms_publication_preflight(empty_draft);
 ASSERT NOT (report->>'can_publish')::boolean;
 ASSERT NOT EXISTS (SELECT FROM jsonb_array_elements(report->'findings') f WHERE f->>'code'='PUB-SOURCE-BEHIND');

 draft := public.cms_create_draft(initial_live,'Publish and Set Live test',gen_random_uuid());
 report := public.cms_publication_preflight(draft);
 result := public.cms_publish_draft(draft,0,publication_request,report->>'validator',report->'heads',true);
 ASSERT public.get_live_content_version()=draft;
 ASSERT EXISTS (SELECT FROM jsonb_array_elements(public.cms_list_publications()) p
  WHERE p->>'version_id'=draft::text AND (p->>'revision')::integer=1 AND (p->>'is_live')::boolean);
 PERFORM public.cms_set_live_content_version(initial_live);
 ASSERT public.cms_publish_draft(draft,0,publication_request,report->>'validator',report->'heads',true)=result;
 ASSERT public.get_live_content_version()=initial_live;
 BEGIN
  PERFORM public.cms_publish_draft(draft,0,publication_request,report->>'validator',report->'heads',false);
  RAISE EXCEPTION 'Changed Set Live payload was accepted';
 EXCEPTION WHEN raise_exception THEN
  ASSERT SQLERRM='Publication request reused with different input or actor';
 END;
END $$;
ROLLBACK;
