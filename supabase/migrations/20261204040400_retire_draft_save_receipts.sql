BEGIN;

-- Draft mutations already serialize on the workspace and validate the
-- caller's expected revision. The browser reloads after an uncertain save.
DO $migration$
DECLARE
 fn regprocedure;
 body text;
 without_read text;
 receipt_read constant text :=
   'SELECT \* INTO receipt FROM cms_private\.receipts[^;]*;[[:space:]]*IF FOUND THEN.*?RETURN[^;]*receipt\.result[^;]*;[[:space:]]*END IF;';
BEGIN
 FOR fn IN SELECT p.oid::regprocedure FROM pg_proc p
   WHERE p.pronamespace='public'::regnamespace AND p.proname=ANY(ARRAY[
     'cms_save_scenario','cms_save_scenario_bundle','cms_save_scenario_content',
     'cms_delete_scenario','cms_save_persona_bundle','cms_delete_persona',
     'cms_save_job','cms_delete_job','cms_save_clothing_price','cms_recover_draft'])
 LOOP
   body:=pg_get_functiondef(fn);
   without_read:=regexp_replace(body,receipt_read,'');
   IF without_read=body THEN RAISE EXCEPTION 'Draft receipt lookup definition drift: %',fn; END IF;
   body:=replace(without_read,'receipt cms_private.receipts;','');
   body:=regexp_replace(body,'\m(bundle_payload|payload)[[:space:]]+jsonb[[:space:]]*:=[[:space:]]*jsonb_build_array[^;]+;','','g');
   body:=regexp_replace(body,'(INSERT INTO|UPDATE) cms_private\.receipts[^;]+;','','g');
   EXECUTE body;
 END LOOP;
 -- Popup saves use the same workspace revision lock as the other draft saves.
 fn:='public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)'::regprocedure;
 body:=pg_get_functiondef(fn);
 without_read:=regexp_replace(body,
   'select \* into prior from cms_private\.receipts[^;]*;[[:space:]]*if found then.*?return prior\.result;[[:space:]]*end if;',
   '', 'i');
 IF without_read=body THEN RAISE EXCEPTION 'Popup draft receipt lookup definition drift'; END IF;
 body:=replace(without_read,'prior cms_private.receipts;','');
 body:=regexp_replace(body,'payload jsonb := jsonb_build_array[^;]*;','','i');
 body:=regexp_replace(body,'insert into cms_private\.receipts[^;]*;','','i');
 EXECUTE body;
 fn:='public.cms_delete_draft(uuid,integer)'::regprocedure;
 body:=pg_get_functiondef(fn);
 body:=replace(body,$token$'cms_private.receipts'::regclass,$token$,'');
 body:=replace(body,$token$'cms_private.receipts',$token$,'');
 EXECUTE body;
 fn:='cms_private.copy_content_graph(uuid,uuid,jsonb)'::regprocedure;
 body:=pg_get_functiondef(fn);
 EXECUTE replace(body,$token$'receipts',$token$,'');

 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND p.prosrc ~ 'cms_private\.receipts\M'
 ) THEN RAISE EXCEPTION 'Legacy draft receipts still have live database callers'; END IF;
END $migration$;

DROP TABLE cms_private.receipts;
NOTIFY pgrst,'reload schema';
COMMIT;
