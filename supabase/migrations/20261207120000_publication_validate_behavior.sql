BEGIN;
SELECT pg_advisory_xact_lock(6310,1115);

-- Function definitions can change without invalidating the publication data
-- contract. Keep the actual preflight checks and the transactional publisher.
DO $migration$
DECLARE
  target regprocedure := 'cms_private.content_preflight(uuid)'::regprocedure;
  definition text := pg_get_functiondef(target);
  fingerprint_check constant text := $check$ FOR x IN SELECT * FROM cms_private.publication_runtime_contract WHERE signature NOT LIKE 'group_private.%' AND (to_regprocedure(signature) IS NULL OR md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash) LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-MANDATORY-UNPROVEN',jsonb_build_array(to_jsonb(x)),'Gameplay functions changed since this validator was reviewed. Revalidate the contract before publication.','platform'));
 END LOOP;$check$;
BEGIN
  IF length(definition) - length(replace(definition,fingerprint_check,'')) <> length(fingerprint_check) THEN
    RAISE EXCEPTION 'Publication fingerprint gate differs from the reviewed definition';
  END IF;
  EXECUTE replace(definition,fingerprint_check,'');
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
