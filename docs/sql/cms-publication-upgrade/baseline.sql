-- Read-only catalog fingerprints of the hosted routines reviewed for this upgrade.
DO $baseline$
DECLARE drift text;
BEGIN
  SELECT string_agg(signature, ', ' ORDER BY signature) INTO drift
  FROM (VALUES
    ('cms_private.content_guard()','16ab221776e54536e7dd150673e86b08'),
    ('cms_private.content_preflight(uuid)','576e27c3684a594fe308aabcd723f91a'),
    ('cms_private.content_row(uuid, text, uuid)','614657f743e38ba5d27c141adba5e772'),
    ('cms_private.create_content_draft(uuid, text, uuid)','d6c87053d77eab4c86aeb26d38e566e3'),
    ('cms_private.immutable_publication()','4bb8cb8eca0169b5bfb092fbd6999435'),
    ('cms_private.mirror_cac_facts(uuid, timestamp with time zone)','c8735dbf2ad963cbd6fd98a31d5c0424'),
    ('cms_private.prevent_popup_cause_removal()','a98d5daa00341c8256dbb077f943a908'),
    ('cms_private.publication_heads()','05436cc6d6dd3a6bdeeb6c2987593931'),
    ('cms_private.publication_rule(text)','3b9215d92e19c166930725c7646a665b'),
    ('cms_private.publish_content_draft(uuid, integer, uuid, text, jsonb)','d9259f3f86a21c5810fea8e0250c18e0'),
    ('cms_private.track_numerical_override()','01504a6398b5925710c01116cc179456'),
    ('cms_private.version_guard()','c589d484b4127d65fb3ba4b432d8cf7a'),
    ('group_private.configure_host_session(boolean, integer)','234600edb537bac861c77b52730b7b71'),
    ('group_private.configure_host_session(boolean, integer, boolean)','9e71127a1e5e63a3d62383dbdaae5913'),
    ('popup_private.job_only_card(text)','a09d26bd8eb56ac4eea10debda10b33c'),
    ('public.cms_create_draft(uuid, text, uuid)','cb4efac015950d25932549d6cd1a1694'),
    ('public.cms_delete_persona(uuid, integer, uuid, uuid)','d13976ab4fbdd7e24886283bc7fc4bec'),
    ('public.cms_delete_scenario(uuid, integer, uuid, uuid)','559ce2da66024ba02591a61e8a9c7de5'),
    ('public.cms_list_publications()','eecec345b51aaad4879cf86cb0a72aa8'),
    ('public.cms_publish_draft(uuid, integer, uuid, text, jsonb)','54a1e67971fd73c9bcb4ea22d09a1329'),
    ('public.cms_read_draft_before_popup_events(uuid)','7c6497cf8a7444e8caf09e78a57b8d8b'),
    ('public.cms_recover_draft(uuid, integer, uuid, text, uuid)','4c163b849920319929892c1ec248ff29'),
    ('public.cms_save_persona_bundle(uuid, integer, uuid, uuid, jsonb, jsonb)','6e743e8fd6fa305f529e258ae5dc042b'),
    ('public.cms_write_popup_event(uuid, integer, uuid, uuid, jsonb)','987043fd21c30d278d9c6131bd0ee9ca'),
    ('public.guard_bill_advancement()','7b4c655fe9ac7fc87649954f1a00d415'),
    ('public.guard_bill_definition()','e44135904c2094544d9c7bc30b1547ac'),
    ('public.guard_bill_occurrence_snapshot()','4087c4094fc1cf0ea6dfa0b75f25557c'),
    ('public.guard_published_library_content()','cf80d61a0aa24dc032c2c3fac6cfc2e6'),
    ('public.guard_scenario_fact_copy()','6b57cf19205927671f180ebac62f4658'),
    ('public.individual_scenario_candidates(uuid, uuid, integer, boolean)','0c6462210cf73e307d5de826dd3f73a5'),
    ('public.jobs_reject_published_changes()','3977753dd659ab187638bb6dc392f92f'),
    ('public.manage_scheduled_scenario_progression()','e0b6ade8e6519691647145048fb78782'),
    ('public.numerical_refresh_state()','ea9a4790a592df2e69f15b2b7ac558bb'),
    ('public.publish_scenario_source_edition(jsonb)','93be33a195580086dc56a1a8cc48487e'),
    ('public.start_individual_playthrough(uuid)','9a52f4e6594eda39da98523a6bfe4a4a')
  ) AS expected(signature, definition_hash)
  WHERE md5(replace(pg_get_functiondef(to_regprocedure(signature)),chr(13),'')) IS DISTINCT FROM definition_hash;
  IF drift IS NOT NULL THEN
    RAISE EXCEPTION 'Hosted CMS definitions changed since review: %', drift;
  END IF;
END $baseline$;

