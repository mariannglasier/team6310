-- Use only the disposable CMS review clone. All writes are rolled back.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
 legacy jsonb:='{"kind":"acs","table":"B25070","numerator":[7,8,9,10],"denominator":[1],"subtract":[11],"average":false}';
 sandy_springs jsonb:=legacy||'{"geography":{"state":"13","place":"68516"}}';
 atlanta jsonb:=legacy||'{"geography":{"state":"13","place":"04000"}}';
 template text:='In {period}, the estimate was {percentage}%.';
 resolved jsonb;
BEGIN
 IF current_setting('cac.fixture_id',true) IS DISTINCT FROM 'general-cpi' THEN
   RAISE EXCEPTION 'This rehearsal requires the owned verification clone';
 END IF;

 PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
 DELETE FROM cms_private.latest_numerical_observations WHERE query IN (legacy,atlanta);
 PERFORM public.record_acs_fact_reading(legacy,2024,35.5,'{}');
 IF cms_private.resolve_fact_template(atlanta,template) IS NOT NULL THEN
   RAISE EXCEPTION 'Atlanta improperly reused the Sandy Springs reading';
 END IF;
 IF cms_private.resolve_fact_template(sandy_springs,template)
   IS DISTINCT FROM cms_private.resolve_fact_template(legacy,template)
 THEN RAISE EXCEPTION 'Explicit default did not reuse the legacy cache'; END IF;

 BEGIN
   PERFORM public.record_acs_fact_reading(atlanta,2024,90,
     '{"geography":"Sandy Springs city, Georgia","state":"13","place":"68516"}');
   RAISE EXCEPTION 'Mismatched ACS evidence was accepted';
 EXCEPTION WHEN raise_exception THEN
   IF SQLERRM IS DISTINCT FROM 'ACS reading geography does not match its connection' THEN RAISE; END IF;
 END;

 PERFORM public.record_acs_fact_reading(atlanta,2024,51.2,
   '{"geography":"Atlanta city, Georgia","state":"13","place":"04000"}');
 resolved:=cms_private.resolve_fact_template(atlanta,template);
 IF resolved->>'display_text' IS DISTINCT FROM 'In 2020–2024, the estimate was 51.2%.'
   OR resolved#>>'{evidence,geography}' IS DISTINCT FROM 'Atlanta city, Georgia'
   OR cms_private.resolve_fact_template(legacy,template)->>'display_text'
      IS DISTINCT FROM 'In 2020–2024, the estimate was 35.5%.'
 THEN RAISE EXCEPTION 'ACS results or provenance crossed geographies'; END IF;
END $test$;
ROLLBACK;
