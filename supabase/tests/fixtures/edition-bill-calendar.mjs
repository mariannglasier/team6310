// Reuses the synthetic CMS catalogue and migration chain from numerical-maintenance.test.mjs.
// Runtime setup is exercised here. Unrelated Auth, Storage and gameplay functions
// in the catalogue fixture are placeholders.
import { readdirSync } from "node:fs";

export async function exerciseBillCalendar(db, read) {
  const migration = (prefix) => {
    const file = readdirSync(
      new URL("../../migrations/", import.meta.url),
    ).find((f) => f.startsWith(prefix));
    return read("../migrations/" + file);
  };
  const fn = (prefix, name) => {
    const source = migration(prefix);
    const starts = source
      .toLowerCase()
      .indexOf("create function " + name + "(");
    if (starts < 0) throw Error(name);
    return source
      .slice(starts)
      .match(/^[\s\S]+?\$\$;/)[0]
      .replace(/^create function/i, "CREATE OR REPLACE FUNCTION");
  };
  for (const prefix of ["20261202170000", "20261202180000"]) {
    await db.exec(migration(prefix));
  }
  await db.exec(fn("20261108020000", "public.guard_scenario_bill_collision"));
  await db.exec(fn("20261108020000", "public.guard_bill_publication"));
  await db.exec(fn("20261108010000", "public.initialize_fresh_bill_schedule"));
  const cap = migration("20261118000000");
  const tail = cap.slice(cap.indexOf("DO $migration$"));
  await db.exec(tail);
  await db.exec(fn("20261118022817", "group_private.build_bill_calendar"));
  await db.exec(
    "INSERT INTO cms_private.publication_runtime_contract SELECT 'public.publish_scenario_source_edition(jsonb)', md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure)) ON CONFLICT DO NOTHING",
  );
  for (const prefix of [
    "20261126204049",
    "20261127194223",
    "20261127204531",
    "20261201000000",
    "20261202000000",
    "20261203000000",
    "20261203000100",
    "20261203000200",
    "20261203000300",
    "20261204000000",
    "20261204031123",
    "20261204040100",
    "20261204040200",
    "20261204040300",
    "20261204040400",
    "20261204040500",
    "20261204040600",
    "20261205000000",
    "20261206000000",
    "20261206050000",
  ]) {
    if (prefix === "20261204031123") {
      const part = migration(prefix);
      await db.exec(
        part
          .slice(
            0,
            part.indexOf("-- 20261203002000_popup_event_scheduling.sql"),
          )
          .replace(/BEGIN;/i, ""),
      );
      await db.exec(
        part.slice(
          part.indexOf("create function popup_private.job_only_card"),
          part.indexOf("create function popup_private.mark_job_only_card"),
        ),
      );
      const candidate = part.slice(
        part.indexOf(
          "create or replace function public.individual_scenario_candidates",
        ),
      );
      await db.exec(candidate.slice(0, candidate.indexOf("$$;") + 3));
    } else {
      if (prefix === "20261205000000")
        await db.exec(
          "ALTER TABLE public.scenario_fact_copy ADD CONSTRAINT scenario_fact_copy_display_text_check CHECK (length(display_text)>0), ADD CONSTRAINT scenario_fact_copy_source_url_check CHECK (length(source_url)>0)",
        );
      if (prefix === "20261206000000")
        await db.exec(
          "CREATE SCHEMA storage; CREATE TABLE storage.buckets(id text, name text, public boolean, file_size_limit integer, allowed_mime_types text[]); CREATE TABLE storage.objects(bucket_id text,name text)",
        );
      if (prefix === "20261206000000")
        await db.exec(
          migration(prefix).split("-- Group appearance")[0] + "COMMIT;",
        );
      else await db.exec(migration(prefix));
    }
  }
  await db.exec(
    "ALTER TABLE public.scenario_bill_links ENABLE ROW LEVEL SECURITY; INSERT INTO public.cac_staff(user_id, active) SELECT auth.uid(), true;",
  );
  // Register the real setup bodies that replaced the runtime placeholders.
  await db.exec(
    "UPDATE cms_private.publication_runtime_contract SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature))) WHERE signature IN ('public.guard_bill_publication()', 'public.initialize_fresh_bill_schedule()', 'public.individual_scenario_candidates(uuid,uuid,integer,boolean)')",
  );
  await db.exec(migration("20261207100000"));
  await db.exec(migration("20261207110000"));
  await db.exec(migration("20261207200420"));
  await db.exec(migration("20261027064542"));
  await db.exec(fn("20261108020000", "public.pay_bill"));
  await db.exec(fn("20261108020000", "public.ignore_bill"));
  await db.exec(fn("20261118022817", "group_private.open_due_bill"));
  await db.exec(fn("20261118022817", "group_private.bill_snapshot"));
  await db.exec(fn("20261118022817", "group_private.control_bill"));
  await db.exec(
    "CREATE TRIGGER open_due_bill BEFORE UPDATE OF current_question_number ON public.group_sessions FOR EACH ROW EXECUTE FUNCTION group_private.open_due_bill()",
  );
  await db.exec(
    "CREATE TRIGGER initialize_fresh_bill_schedule AFTER INSERT ON public.playthroughs FOR EACH ROW EXECUTE FUNCTION public.initialize_fresh_bill_schedule(); CREATE TRIGGER content_versions_guard_bill_publication BEFORE UPDATE ON public.content_versions FOR EACH ROW EXECUTE FUNCTION public.guard_bill_publication();",
  );
  await db.exec(
    read("edition-bill-calendar.sql").replace(/^\\set[^\n]*\n/m, ""),
  );
  console.log("Edition bill calendar tests passed");
  await db.exec(read("popup-cpi-publication.sql"));
  console.log("Popup CPI publication tests passed");
  await db.exec(migration("20261207204204"));
  await db.exec(read("choice-cpi-backfill.sql"));
  console.log("Scenario choice CPI backfill tests passed");
}
