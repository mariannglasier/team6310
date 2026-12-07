BEGIN;

DO $migration$
DECLARE
 fn regprocedure := 'public.cms_delete_published_edition(uuid,uuid,jsonb,text)'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := $old$ IF EXISTS (SELECT FROM jsonb_array_elements((plan->'personas')||(plan->'choices')||(plan->'bills')) m
   WHERE NOT (m->>'valid')::boolean) THEN
  RAISE EXCEPTION 'Resolve invalid mappings before deleting';
 END IF;$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Edition deletion mapping guard requires review';
 END IF;
 EXECUTE replace(body,anchor,$new$
 -- Invalid suggestions count as unmapped when staff commit the reviewed
 -- deletion. Normalize personas first, since they determine eligible bills
 -- and choices. Rebuild each plan under the same locks and transaction.
 FOREACH item IN ARRAY ARRAY['personas','choices','bills'] LOOP
  IF EXISTS (SELECT FROM jsonb_array_elements(plan->item) m WHERE NOT (m->>'valid')::boolean) THEN
   p_mappings:=jsonb_set(p_mappings,ARRAY[item],coalesce(p_mappings->item,'{}'::jsonb)||
    (SELECT jsonb_object_agg(m->>'id',NULL::uuid) FROM jsonb_array_elements(plan->item) m
     WHERE NOT (m->>'valid')::boolean));
   plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);
  END IF;
 END LOOP;$new$);
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
