BEGIN;

DO $migration$
DECLARE
  signature regprocedure := 'cms_private.track_numerical_override()'::regprocedure;
  original text := pg_get_functiondef(signature);
  old_check constant text := $old$IF old_row->a.column_name IS DISTINCT FROM new_row->a.column_name THEN UPDATE cms_private.numerical_associations SET overridden=true WHERE version_id=a.version_id AND association_id=a.association_id; END IF;$old$;
  new_check constant text := $new$IF a.status='confirmed' AND old_row->a.column_name IS DISTINCT FROM new_row->a.column_name THEN
   RAISE EXCEPTION 'Pause automatic updates before editing this amount' USING ERRCODE='22023';
  END IF;$new$;
BEGIN
  IF length(original) - length(replace(original, old_check, '')) <> length(old_check) THEN
    RAISE EXCEPTION 'Unexpected numerical amount guard definition';
  END IF;
  EXECUTE replace(original, old_check, new_check);
END $migration$;

-- This is a storage migration, so the converted flags do not represent staff actions.
ALTER TABLE cms_private.numerical_associations DISABLE TRIGGER association_audit;
CREATE TEMP TABLE converted_numerical_versions ON COMMIT DROP AS
WITH converted AS (
  UPDATE cms_private.numerical_associations
  SET status = CASE WHEN status = 'confirmed' THEN 'paused' ELSE status END,
      overridden = false
  WHERE overridden
  RETURNING version_id
)
SELECT DISTINCT version_id FROM converted;
ALTER TABLE cms_private.numerical_associations ENABLE TRIGGER association_audit;

INSERT INTO cms_private.association_revisions AS revisions(version_id,revision)
SELECT version_id,1 FROM converted_numerical_versions
ON CONFLICT(version_id) DO UPDATE SET revision=revisions.revision+1;

UPDATE cms_private.workspaces w SET revision=w.revision+1
FROM converted_numerical_versions converted, public.content_versions edition
WHERE w.version_id=converted.version_id AND edition.version_id=w.version_id
  AND edition.status='draft' AND edition.published_at IS NULL;

NOTIFY pgrst,'reload schema';
COMMIT;
