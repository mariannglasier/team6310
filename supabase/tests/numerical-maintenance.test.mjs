// Disposable PostgreSQL/WASM only; never connects to Supabase or an existing DB.
// PGLITE_MODULE=/tmp/cac-refresh-test-deps/node_modules/@electric-sql/pglite/dist/index.js node supabase/tests/shared-content-copy.test.mjs
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { exerciseBillCalendar } from "./fixtures/edition-bill-calendar.mjs";
import { exerciseRefreshWorker } from "./fixtures/refresh-worker.mjs";
import { readFileSync, readdirSync } from "node:fs";
const { PGlite } = await import(
  process.env.PGLITE_MODULE || "@electric-sql/pglite"
);
const db = new PGlite();
const testBillCalendar = process.argv.includes("--bill-calendar");
const read = (p) =>
  readFileSync(new URL(p, import.meta.url), "utf8").replaceAll("\r\n", "\n");
const ref = JSON.parse(
  read("../../docs/sql/cms_hosted_reference_20261125.json"),
);
const tables = [
  "jobs",
  "personas",
  "scenarios",
  "choices",
  "persona_expenses",
  "statistics",
  "cac_support_effects",
  "scenario_statistics",
  "scenario_library_metadata",
  "scenario_fact_copy",
  "scenario_bill_links",
  "scenario_edition_prices",
];
const uuid = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
try {
  const engine = (await db.query("SHOW server_version_num")).rows[0]
    .server_version_num;
  assert.equal(
    Math.floor(Number(engine) / 10000),
    17,
    "PostgreSQL 17 fixture required",
  );
  await db.exec(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
 CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY,is_anonymous boolean,aud text,role text);
 CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql AS $$ SELECT coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb $$;
 CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$ SELECT CASE WHEN coalesce(auth.jwt()->>'role',current_setting('test.role',true))='service_role' THEN NULL ELSE coalesce((auth.jwt()->>'sub')::uuid,'${uuid(1)}'::uuid) END $$;
 CREATE FUNCTION auth.role() RETURNS text LANGUAGE sql AS $$ SELECT coalesce(auth.jwt()->>'role',current_setting('test.role',true),'authenticated') $$;
 CREATE FUNCTION public.is_cac_staff() RETURNS boolean LANGUAGE sql SECURITY DEFINER AS $$ SELECT current_setting('test.staff',true)='true' AND auth.jwt()->>'is_anonymous' IS DISTINCT FROM 'true' $$;
 SET test.staff='true'; INSERT INTO auth.users(id) VALUES('${uuid(1)}');`);
  const selected = ["content_versions", "categories", ...tables];
  for (const t of selected) {
    const cols = ref.columns
      .filter((c) => c.table === t)
      .map(
        (c) =>
          `${c.name} ${c.type}${c.generated ? ` GENERATED ALWAYS AS (${c.default}) STORED` : c.default ? ` DEFAULT ${c.default}` : ""}`,
      );
    await db.exec(
      `CREATE TABLE ${t.includes(".") ? t : "public." + t} (${cols.join(",")})`,
    );
    for (const c of ref.constraints.filter(
      (c) => c.table === t && ["p", "u"].includes(c.type),
    ))
      await db.exec(`ALTER TABLE ${t} ADD ${c.definition}`);
  }
  for (const t of selected)
    for (const c of ref.constraints.filter(
      (c) => c.table === t && c.type === "f",
    )) {
      const target = c.definition
        .match(/REFERENCES ([\w.]+)/)?.[1]
        ?.replace("public.", "");
      if (selected.includes(target))
        await db.exec(`ALTER TABLE ${t} ADD ${c.definition}`);
    }
  await db.exec(
    read("../migrations/20261117020650_cms_scenario_workspace.sql"),
  );
  const ids = {};
  for (const [i, t] of selected.entries()) ids[t] = uuid(100 + i);
  await db.query(
    "INSERT INTO content_versions(version_id,version_number,status) VALUES($1,1,'draft')",
    [ids.content_versions],
  );
  await db.query(
    "INSERT INTO categories(category_id,name) VALUES($1,'Fixture')",
    [ids.categories],
  );
  const idCol = {
    jobs: "job_id",
    personas: "persona_id",
    scenarios: "scenario_id",
    choices: "choice_id",
    persona_expenses: "expense_id",
    statistics: "statistic_id",
    cac_support_effects: "support_effect_id",
  };
  const rows = {};
  for (const t of tables) {
    const row = {};
    for (const c of ref.columns.filter((c) => c.table === t && !c.generated)) {
      if (c.default || !c.not_null) continue;
      row[c.name] =
        c.type === "uuid"
          ? uuid(999)
          : c.type === "boolean"
            ? false
            : c.type.includes("numeric") ||
                c.type.includes("integer") ||
                c.type === "smallint"
              ? 1
              : c.type.includes("timestamp")
                ? "2026-01-01T00:00:00Z"
                : "Custom narrative";
    }
    row.version_id = ids.content_versions;
    if (idCol[t]) row[idCol[t]] = ids[t];
    for (const c of ref.constraints.filter(
      (c) => c.table === t && c.type === "f",
    )) {
      const m = c.definition.match(
        /FOREIGN KEY \((\w+)\) REFERENCES (?:public\.)?(\w+)/,
      );
      if (m && ids[m[2]]) row[m[1]] = ids[m[2]];
    }
    if (t === "jobs")
      Object.assign(row, { median_hourly_wage: 12.25, hours_per_week: 31 });
    if (t === "scenarios")
      Object.assign(row, {
        title: "Custom scenario",
        description: "Authored prose",
        schedule_type: "scheduled",
        default_day: 4,
      });
    if (t === "choices")
      Object.assign(row, {
        choice_text: "Duplicate wording",
        response_text: "Staff response",
        balance_change: -7.5,
        next_scenario_id: ids.scenarios,
      });
    if (t === "scenario_library_metadata")
      Object.assign(row, {
        library_key: "D061",
        engine: "ordinary",
        enabled: false,
      });
    if (t === "scenario_fact_copy")
      Object.assign(row, {
        fact_role: "general",
        evidence: { custom: true },
        semantic_key: "staff:custom",
      });
    if (t === "scenario_statistics") row.fact_role = "general";
    if (t === "scenario_edition_prices")
      Object.assign(row, {
        clothing_cost: 73,
        source_snapshot: { provider: "fixture" },
      });
    rows[t] = row;
    const cols = Object.keys(row);
    await db.query(
      `INSERT INTO ${t}(${cols.join(",")}) SELECT ${cols.join(",")} FROM jsonb_populate_record(NULL::${t},$1)`,
      [row],
    );
  }
  const duplicate = { ...rows.choices, choice_id: uuid(555) };
  await db.query(
    "INSERT INTO choices SELECT (jsonb_populate_record(NULL::choices,$1)).*",
    [duplicate],
  );
  await db.query(
    "UPDATE content_versions SET status='published',published_at=now() WHERE version_id=$1",
    [ids.content_versions],
  );
  const original = JSON.stringify(
    (
      await db.query(
        "SELECT to_jsonb(p) AS row FROM personas p WHERE version_id=$1",
        [ids.content_versions],
      )
    ).rows,
  );
  await db.exec(read("../migrations/20261126045554_shared_content_copy.sql"));

  // Runtime table shapes are captured metadata; no hosted connection. Group and
  // unrelated gameplay RPC bodies below are explicit fixture stubs, not gameplay tests.
  await db.exec("CREATE SCHEMA group_private");
  for (const t of [...new Set(ref.columns.map((c) => c.table))]) {
    if (selected.includes(t)) continue;
    const cols = ref.columns
      .filter((c) => c.table === t)
      .map(
        (c) =>
          `${c.name} ${c.type}${testBillCalendar && c.default ? " DEFAULT " + c.default : ""}`,
      );
    if (cols.length)
      await db.exec(
        `CREATE TABLE ${t.includes(".") ? t : "public." + t} (${cols.join(",")})`,
      );
  }
  // Preserve runtime PK/unique/FK metadata too; runtime bodies remain explicit stubs.
  const runtimeTables = [...new Set(ref.columns.map((c) => c.table))].filter(
    (t) => !selected.includes(t),
  );
  for (const t of runtimeTables)
    for (const c of ref.constraints.filter(
      (c) => c.table === t && ["p", "u"].includes(c.type),
    ))
      await db.exec(`ALTER TABLE ${t} ADD ${c.definition}`);
  for (const t of runtimeTables)
    for (const c of ref.constraints.filter(
      (c) => c.table === t && c.type === "f",
    )) {
      const target = c.definition
        .match(/REFERENCES ([\w.]+)/)?.[1]
        ?.replace("public.", "");
      if (
        selected.includes(target) ||
        runtimeTables.includes(target) ||
        target === "auth.users"
      )
        await db.exec(`ALTER TABLE ${t} ADD ${c.definition}`);
    }
  await db.exec(`
 CREATE FUNCTION group_private.control_session(uuid,text) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION group_private.configure_host_session(boolean,integer) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION group_private.read_session_state(uuid) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION group_private.read_session_state_month(uuid) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION public.manage_scheduled_scenario_progression() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RETURN NEW; END$$;
 CREATE FUNCTION public.guard_bill_publication() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RETURN NEW; END$$;
 CREATE FUNCTION public.initialize_fresh_bill_schedule() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RETURN NEW; END$$;
 CREATE FUNCTION public.submit_scenario_decision(uuid,uuid,uuid) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION public.submit_employment_action(uuid,uuid,integer,jsonb) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;
 CREATE FUNCTION public.get_event_recap_facts(uuid,text) RETURNS jsonb LANGUAGE sql AS $$SELECT '{}'::jsonb$$;`);
  for (const f of readdirSync(new URL("../migrations/", import.meta.url))
    .filter((f) => f.includes("_cms_"))
    .sort()) {
    if (f === "20261117020650_cms_scenario_workspace.sql") continue;
    await db.exec(read("../migrations/" + f));
  }
  await db.exec(
    read("../migrations/20261118000000_six_bill_run_cap.sql")
      .split("-- Keep the installed")[0]
      .replace("BEGIN;", "") + "COMMIT;",
  );
  await db.exec(
    read("../migrations/20261125211451_individual_publication_routing.sql"),
  );
  await db.exec(
    "UPDATE scenario_fact_copy SET source_url='https://example.org/fixture'; UPDATE choices SET upfront_cost=0,requires_cac=false",
  );
  // Valid minimal graph, including two households and two startable jobs.
  await db.query(
    `UPDATE personas SET description='Staff household',starting_job_id=NULL,weekly_income=0,general_starting_balance=100,has_english_skills=false,has_computer_skills=false WHERE version_id=$1`,
    [ids.content_versions],
  );
  await db.query(
    `UPDATE jobs SET soc_code='41-2011',reviewed_at=now(),is_active=true,is_approved=true,needs_english_skills=false,needs_computer_skills=false,wage_year=2025 WHERE version_id=$1`,
    [ids.content_versions],
  );
  for (const [t, key, n] of [
    ["personas", "persona_id", 600],
    ["jobs", "job_id", 601],
  ]) {
    const row = (await db.query(`SELECT to_jsonb(r) row FROM ${t} r LIMIT 1`))
      .rows[0].row;
    row[key] = uuid(n);
    if (t === "jobs") row.soc_code = "41-2012";
    const cols = ref.columns
      .filter((c) => c.table === t && !c.generated)
      .map((c) => c.name)
      .join(",");
    await db.query(
      `INSERT INTO ${t}(${cols}) SELECT ${cols} FROM jsonb_populate_record(NULL::${t},$1)`,
      [row],
    );
  }
  const retired = {
    ...(await db.query("SELECT to_jsonb(s) row FROM scenarios s LIMIT 1"))
      .rows[0].row,
    scenario_id: uuid(850),
    title: "Retired D019",
  };
  await db.query(
    "INSERT INTO scenarios SELECT (jsonb_populate_record(NULL::scenarios,$1)).*",
    [retired],
  );
  await db.query(
    "INSERT INTO scenario_library_metadata(scenario_id,version_id,library_key,engine,enabled,requires_employment) VALUES($1,$2,'D019','ordinary',false,false)",
    [uuid(850), ids.content_versions],
  );
  await db.exec(
    read("../migrations/20261126051857_numerical_maintenance_publication.sql"),
  );

  if (testBillCalendar) {
    await exerciseBillCalendar(db, read);
    await db.close();
    process.exit(0);
  }
  if (process.env.TEST_RENDERED === "1") {
    // Compile/test only resolved function definitions, not the installer/gate/DDL.
    const definitions = JSON.parse(
      execFileSync(
        "python3",
        [
          "-c",
          "import sys,json;sys.path.insert(0,'tools');import sqlparse;from build_cms_installation import strip_leading_comments;print(json.dumps([s for raw in sqlparse.split(open('docs/sql/install_cms_on_existing_database.sql').read()) if (s:=strip_leading_comments(raw)).startswith(('CREATE FUNCTION ','CREATE OR REPLACE FUNCTION '))]))",
        ],
        { encoding: "utf8", cwd: new URL("../../", import.meta.url) },
      ),
    );
    for (const definition of definitions) {
      if (/FUNCTION cms_private.verify_installation/.test(definition)) continue;
      await db.exec(
        definition.replace(/^CREATE FUNCTION /, "CREATE OR REPLACE FUNCTION "),
      );
    }
  }

  if (process.env.TEST_RENDERED === "1") {
    await db.exec(
      "CREATE SCHEMA cron; CREATE TABLE cron.job(jobid bigint); CREATE SCHEMA supabase_migrations",
    );
    const preserved = (
      await db.query("SELECT cms_private.installation_snapshot() snapshot")
    ).rows[0].snapshot;
    assert.ok(preserved.relations["public.personas"]);
    assert.deepEqual(
      (await db.query("SELECT cms_private.installation_snapshot() snapshot"))
        .rows[0].snapshot,
      preserved,
    );
    const hash = (
      await db.query(
        "SELECT md5(pg_get_functiondef('public.publish_scenario_source_edition(jsonb)'::regprocedure)) hash",
      )
    ).rows[0].hash;
    assert.ok(
      read("../../docs/sql/install_cms_on_existing_database.sql").includes(
        "VALUES('public.publish_scenario_source_edition(jsonb)','" +
          hash +
          "')",
      ),
      "rendered publisher hash matches compiled literal definition",
    );
  }
  const draft = (
    await db.query(
      "SELECT cms_create_draft($1,'Numerical association fixture',$2) id",
      [ids.content_versions, uuid(700)],
    )
  ).rows[0].id;
  await db.query(
    "INSERT INTO cms_private.choice_order(version_id,choice_id,position) SELECT version_id,choice_id,(row_number() OVER(ORDER BY choice_id DESC)-1)::integer FROM choices WHERE version_id=$1",
    [draft],
  );
  const authoredOrder = (
    await db.query(
      "SELECT choice_id FROM cms_private.choice_order WHERE version_id=$1 ORDER BY position",
      [draft],
    )
  ).rows.map((r) => r.choice_id);
  const wage = (
    await db.query(
      "SELECT draft_id FROM cms_private.lineage WHERE version_id=$1 AND table_name='jobs' AND source_id=$2",
      [draft, ids.jobs],
    )
  ).rows[0].draft_id;
  await db.query(
    "SELECT cms_confirm_numerical_association($1,0,$2,'jobs',$3,'median_hourly_wage',$4,$5)",
    [
      draft,
      uuid(701),
      wage,
      uuid(702),
      {
        contract: "numerical-provider-v1",
        kind: "wage",
        soc: "41-2011",
        area: rows.jobs.area_code ?? "12060",
      },
    ],
  );
  const review = (
    await db.query("SELECT cms_publication_preflight($1) report", [draft])
  ).rows[0].report;
  assert.equal(
    review.can_publish,
    true,
    JSON.stringify(review.findings.filter((x) => x.severity === "blocker")),
  );
  await db.query("SELECT cms_publish_draft($1,$2,$3,$4,$5)", [
    draft,
    review.revision,
    uuid(703),
    review.validator,
    review.heads,
  ]);
  const pin = uuid(730),
    session = uuid(731);
  const offered = (
    await db.query(
      "SELECT persona_id FROM personas WHERE version_id=$1 LIMIT 1",
      [draft],
    )
  ).rows[0].persona_id;
  await db.query(
    "INSERT INTO playthroughs(playthrough_id,version_id,persona_id,current_balance,status) VALUES($1,$2,$3,123.45,'active')",
    [pin, draft, offered],
  );
  await db.query(
    "INSERT INTO group_sessions(session_id,version_id,status) VALUES($1,$2,'active')",
    [session, draft],
  );
  const expense = (
    await db.query(
      "SELECT expense_id FROM persona_expenses WHERE version_id=$1 LIMIT 1",
      [draft],
    )
  ).rows[0].expense_id;
  await db.query(
    "INSERT INTO playthrough_expenses(playthrough_expense_id,playthrough_id,expense_id,version_id,due_day,amount_due,name_snapshot,late_fee_amount) VALUES($1,$2,$3,$4,6,22.50,'Unpaid fixture',3)",
    [uuid(732), pin, expense, draft],
  );
  const unpaid = (
    await db.query("SELECT to_jsonb(r) row FROM playthrough_expenses r")
  ).rows;
  const histories = (
    await db.query("SELECT to_jsonb(r) row FROM playthroughs r")
  ).rows;
  const groups = (
    await db.query("SELECT to_jsonb(r) row FROM group_sessions r")
  ).rows;
  await db.exec("SET test.role='service_role'; SET test.staff='false'");
  const state = (await db.query("SELECT numerical_refresh_state() state"))
    .rows[0].state;
  const payload = {
    contract: "cms-numerical-v1",
    request_id: uuid(704),
    source_version: draft,
    association_revision: state.association_revision,
    observations: [
      {
        source_id: uuid(702),
        observation_id: uuid(705),
        value_cents: 1400,
        provenance: {
          provider: "fixture",
          period: "2026",
          association_definition: state.associations[0].definition,
        },
      },
    ],
  };
  const published = (
    await db.query("SELECT publish_scenario_source_edition($1) id", [payload])
  ).rows[0].id;
  assert.notEqual(published, draft);
  assert.ok(
    (
      await db.query(
        "SELECT bool_and(weekly_gross_income=round(median_hourly_wage*hours_per_week,2)) derived FROM jobs WHERE version_id=$1",
        [published],
      )
    ).rows[0].derived,
    "gross income is database-derived",
  );

  assert.deepEqual(
    (
      await db.query(
        "SELECT l.source_id FROM cms_private.choice_order o JOIN cms_private.lineage l ON l.version_id=o.version_id AND l.table_name='choices' AND l.draft_id=o.choice_id WHERE o.version_id=$1 ORDER BY o.position",
        [published],
      )
    ).rows.map((r) => r.source_id),
    authoredOrder,
    "duplicate-text choice ordering survives under lineage",
  );
  assert.equal(
    (
      await db.query(
        "SELECT enabled FROM scenario_library_metadata WHERE version_id=$1 AND library_key='D019'",
        [published],
      )
    ).rows[0].enabled,
    false,
    "D019 remains retired",
  );

  assert.deepEqual(
    (await db.query("SELECT to_jsonb(r) row FROM playthroughs r")).rows,
    histories,
  );
  assert.deepEqual(
    (await db.query("SELECT to_jsonb(r) row FROM group_sessions r")).rows,
    groups,
  );
  assert.deepEqual(
    (await db.query("SELECT to_jsonb(r) row FROM playthrough_expenses r")).rows,
    unpaid,
    "unpaid obligations unchanged",
  );
  assert.deepEqual(
    (await db.query("SELECT cms_private.publication_heads() heads")).rows[0]
      .heads,
    { individual: published, group: published },
  );
  assert.equal(
    (await db.query("SELECT publish_scenario_source_edition($1) id", [payload]))
      .rows[0].id,
    published,
    "exact retry",
  );
  assert.equal(
    (
      await db.query("SELECT median_hourly_wage FROM jobs WHERE job_id=$1", [
        wage,
      ])
    ).rows[0].median_hourly_wage,
    "12.25",
    "source stays immutable",
  );
  assert.equal(
    (
      await db.query(
        "SELECT principal FROM cms_private.publications WHERE version_id=$1",
        [published],
      )
    ).rows[0].principal,
    "maintenance",
  );
  assert.equal(
    (
      await db.query(
        "SELECT count(*) FROM cms_private.maintenance_capabilities",
      )
    ).rows[0].count,
    0,
  );

  const count = async () =>
    Number(
      (await db.query("SELECT count(*) FROM content_versions")).rows[0].count,
    );
  const beforeNoop = await count();
  const next = {
    ...payload,
    source_version: published,
    request_id: uuid(706),
    observations: [{ ...payload.observations[0], observation_id: uuid(707) }],
  };
  assert.equal(
    (await db.query("SELECT publish_scenario_source_edition($1) id", [next]))
      .rows[0].id,
    published,
  );
  assert.equal(
    await count(),
    beforeNoop,
    "no-op observation does not allocate edition",
  );
  await assert.rejects(
    () =>
      db.query("SELECT publish_scenario_source_edition($1)", [
        { ...payload, observations: [] },
      ]),
    /identity reused/,
  );
  await assert.rejects(
    () =>
      db.query("SELECT publish_scenario_source_edition($1)", [
        { ...payload, request_id: uuid(708) },
      ]),
    /Stale/,
  );
  await assert.rejects(
    () =>
      db.query("SELECT publish_scenario_source_edition($1)", [{ cards: [] }]),
    /contract required/,
  );
  await assert.rejects(
    () =>
      db.query("SELECT cms_create_draft($1,'Denied service staff RPC',$2)", [
        published,
        uuid(709),
      ]),
    /Active staff/,
  );
  // A maintenance copy with zero projection is exactly preserved, and rolled back.
  await db.exec("BEGIN");
  const cap = uuid(710);
  await db.query(
    "INSERT INTO cms_private.maintenance_capabilities VALUES($1,$2,$3,pg_current_xact_id())",
    [cap, published, uuid(711)],
  );
  const snapshot = (
    await db.query("SELECT cms_private.content_snapshot($1) snapshot", [
      published,
    ])
  ).rows[0].snapshot;
  assert.equal(
    (
      await db.query(
        "SELECT cms_private.create_content_draft($1,'No change proof',$2) id",
        [published, uuid(711)],
      )
    ).rows[0].id,
    cap,
  );
  await db.query("SELECT cms_private.verify_numerical_graph($1,$2)", [
    snapshot,
    cap,
  ]);
  await db.exec("ROLLBACK");
  assert.equal(await count(), beforeNoop);
  await assert.rejects(
    () =>
      db.query("SELECT publish_scenario_source_edition($1)", [
        {
          ...next,
          request_id: uuid(840),
          observations: [
            {
              ...next.observations[0],
              observation_id: uuid(841),
              value_cents: 1600,
              provenance: {
                ...next.observations[0].provenance,
                period: "2025",
              },
            },
          ],
        },
      ]),
    /predates accepted/,
  );
  // Failure injection after cloning: no partially updated content or observation.
  await db.exec(`CREATE FUNCTION public.test_corrupt_projection() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN NEW.description:='corruption'; RETURN NEW; END$$;
 CREATE TRIGGER test_corrupt BEFORE UPDATE ON jobs FOR EACH ROW EXECUTE FUNCTION test_corrupt_projection()`);
  const failure = {
    ...next,
    request_id: uuid(712),
    observations: [
      { ...next.observations[0], observation_id: uuid(713), value_cents: 1500 },
    ],
  };
  await assert.rejects(
    () => db.query("SELECT publish_scenario_source_edition($1)", [failure]),
    /PRESERVATION/,
  );
  assert.equal(await count(), beforeNoop);
  assert.equal(
    (
      await db.query(
        "SELECT count(*) FROM cms_private.numerical_observations WHERE observation_id=$1",
        [uuid(713)],
      )
    ).rows[0].count,
    0,
  );
  await db.exec(
    "DROP TRIGGER test_corrupt ON jobs; DROP FUNCTION test_corrupt_projection()",
  );
  await db.exec(`CREATE FUNCTION public.test_fail_finalize() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN IF NEW.status='published' THEN RAISE EXCEPTION 'injected finalize failure'; END IF; RETURN NEW; END$$;
 CREATE TRIGGER test_finalize BEFORE UPDATE ON content_versions FOR EACH ROW EXECUTE FUNCTION test_fail_finalize()`);
  await assert.rejects(
    () => db.query("SELECT publish_scenario_source_edition($1)", [failure]),
    /injected finalize/,
  );
  assert.equal(await count(), beforeNoop);
  await db.exec(
    "DROP TRIGGER test_finalize ON content_versions; DROP FUNCTION test_fail_finalize()",
  );
  await assert.rejects(
    () =>
      db.query("UPDATE choices SET choice_text='bad' WHERE version_id=$1", [
        published,
      ]),
    /immutable/,
  );
  await assert.rejects(
    () =>
      db.query(
        "INSERT INTO content_versions(version_id,version_number,status) VALUES($1,1,'draft')",
        [uuid(720)],
      ),
    /shared CMS/,
  );
  // Real Edge handler → unchanged provider math → confirmed associations → actual SQL lifecycle.
  const worker = await exerciseRefreshWorker(db);
  assert.equal(worker.result.status, "published");
  assert.notEqual(worker.result.versionId, published);
  assert.equal(
    worker.run.result.projection.payload.contract,
    "cms-numerical-v1",
  );
  assert.equal(
    worker.run.result.numerical.cards,
    undefined,
    "provider output contains no authored cards",
  );
  assert.equal(
    (
      await db.query(
        "SELECT median_hourly_wage FROM jobs WHERE version_id=$1 AND job_id IN (SELECT row_id FROM cms_private.numerical_associations WHERE version_id=$1)",
        [worker.result.versionId],
      )
    ).rows[0].median_hourly_wage,
    "15.00",
  );
  // Branch-local staff edits, unchanged save, sticky override, explicit resumption.
  await db.exec("SET test.role='authenticated'; SET test.staff='true'");
  const branch = async (n) =>
    (
      await db.query("SELECT cms_create_draft($1,'Branch fixture',$2) id", [
        published,
        uuid(n),
      ])
    ).rows[0].id;
  const left = await branch(721),
    right = await branch(722);
  const associated = async (v) =>
    (
      await db.query(
        "SELECT * FROM cms_private.numerical_associations WHERE version_id=$1",
        [v],
      )
    ).rows[0];
  const l = await associated(left);
  await db.query("SELECT cms_save_job($1,0,$2,$3,$4)", [
    left,
    uuid(723),
    l.row_id,
    { median_hourly_wage: 14 },
  ]);
  assert.equal((await associated(left)).overridden, false);
  await db.query("SELECT cms_save_job($1,1,$2,$3,$4)", [
    left,
    uuid(724),
    l.row_id,
    { median_hourly_wage: 17 },
  ]);
  assert.equal((await associated(left)).overridden, true);
  assert.equal(
    (await associated(right)).overridden,
    false,
    "sibling branch ownership unaffected",
  );
  await db.query("SELECT cms_save_job($1,2,$2,$3,$4)", [
    left,
    uuid(725),
    l.row_id,
    { median_hourly_wage: 14 },
  ]);
  assert.equal(
    (await associated(left)).overridden,
    true,
    "returning to old amount does not resume updates",
  );
  await db.query(
    "SELECT cms_confirm_numerical_association($1,3,$2,$3,$4,$5,$6,$7)",
    [
      left,
      l.association_id,
      l.table_name,
      l.row_id,
      l.column_name,
      l.source_id,
      l.definition,
    ],
  );
  assert.equal((await associated(left)).overridden, false);
  await db.query("SELECT cms_save_job($1,4,$2,$3,$4)", [
    left,
    uuid(726),
    l.row_id,
    { area_code: "99999" },
  ]);
  assert.equal((await associated(left)).status, "ambiguous");
  await db.query("SELECT cms_delete_draft($1,5)", [left]);
  assert.equal(
    (
      await db.query(
        "SELECT count(*) FROM content_versions WHERE version_id=$1",
        [left],
      )
    ).rows[0].count,
    0,
  );
  const minimum = await branch(851);
  const unusedPersona = (
    await db.query(
      "SELECT p.persona_id FROM personas p WHERE p.version_id=$1 AND NOT EXISTS(SELECT 1 FROM scenarios s WHERE s.persona_intent=p.persona_id) AND NOT EXISTS(SELECT 1 FROM persona_expenses e WHERE e.persona_id=p.persona_id) LIMIT 1",
      [minimum],
    )
  ).rows[0].persona_id;
  await db.query("SELECT cms_delete_persona($1,0,$2,$3)", [
    minimum,
    uuid(852),
    unusedPersona,
  ]);
  const minimumReport = (
    await db.query("SELECT cms_publication_preflight($1) report", [minimum])
  ).rows[0].report;
  assert.equal(minimumReport.can_publish, false);
  assert.ok(
    minimumReport.findings.some(
      (f) => f.code === "PER-CATALOG" && f.severity === "blocker",
    ),
    "two-persona minimum is enforced by shared preflight",
  );
  // All six destinations, including two updates on one choice and equal-valued
  // job rows with different numeric scales, use the same complete graph check.
  const current = (
    await db.query("SELECT cms_private.publication_heads() heads")
  ).rows[0].heads.individual;
  const full = (
    await db.query("SELECT cms_create_draft($1,'Six-field fixture',$2) id", [
      current,
      uuid(900),
    ])
  ).rows[0].id;
  const choice = (
    await db.query(
      "SELECT choice_id FROM choices WHERE version_id=$1 LIMIT 1",
      [full],
    )
  ).rows[0].choice_id;
  const bill = (
    await db.query(
      "SELECT expense_id FROM persona_expenses WHERE version_id=$1 LIMIT 1",
      [full],
    )
  ).rows[0].expense_id;
  const destinations = [
    [
      "scenario_edition_prices",
      full,
      "clothing_cost",
      { kind: "slot", key: "clothing", calculation: { amount: 60 } },
      8000,
    ],
    [
      "persona_expenses",
      bill,
      "amount",
      {
        kind: "rent",
        profile: "fixture",
        calculation: {
          zipCodes: ["30328"],
          household: { bedrooms: 1, share: 1 },
        },
      },
      2250,
    ],
    [
      "persona_expenses",
      bill,
      "late_fee_amount",
      { kind: "slot", key: "fixture:fee", calculation: { amount: 3 } },
      300,
    ],
    [
      "choices",
      choice,
      "balance_change",
      {
        kind: "slot",
        key: "fixture:choice",
        sign: -1,
        calculation: { amount: 9 },
      },
      -900,
    ],
    [
      "choices",
      choice,
      "upfront_cost",
      { kind: "slot", key: "fixture:upfront", calculation: { amount: 2 } },
      200,
    ],
  ];
  for (const [i, [table, row, column, definition]] of destinations.entries())
    await db.query(
      "SELECT cms_confirm_numerical_association($1,$2,$3,$4,$5,$6,$7,$8)",
      [
        full,
        i,
        uuid(910 + i),
        table,
        row,
        column,
        uuid(920 + i),
        { contract: "numerical-provider-v1", ...definition },
      ],
    );
  const otherJob = (
    await db.query(
      "SELECT job_id FROM jobs WHERE version_id=$1 AND job_id NOT IN(SELECT row_id FROM cms_private.numerical_associations WHERE version_id=$1 AND table_name='jobs') LIMIT 1",
      [full],
    )
  ).rows[0].job_id;
  await db.query("SELECT cms_save_job($1,5,$2,$3,$4)", [
    full,
    uuid(930),
    otherJob,
    { median_hourly_wage: 14 },
  ]);
  const fullReview = (
    await db.query("SELECT cms_publication_preflight($1) report", [full])
  ).rows[0].report;
  await db.query("SELECT cms_publish_draft($1,$2,$3,$4,$5)", [
    full,
    fullReview.revision,
    uuid(931),
    fullReview.validator,
    fullReview.heads,
  ]);
  await db.exec("SET test.role='service_role'; SET test.staff='false'");
  const fullState = (await db.query("SELECT numerical_refresh_state() state"))
    .rows[0].state;
  const sixObservations = fullState.associations.map((a, i) => ({
    source_id: a.source_id,
    observation_id: uuid(940 + i),
    value_cents:
      a.table_name === "jobs"
        ? 1400
        : destinations.find(
            ([table, , column]) =>
              table === a.table_name && column === a.column_name,
          )[4],
    provenance: { period: "2026", association_definition: a.definition },
  }));
  const sixVersion = (
    await db.query("SELECT publish_scenario_source_edition($1) id", [
      {
        contract: "cms-numerical-v1",
        request_id: uuid(950),
        source_version: full,
        association_revision: fullState.association_revision,
        observations: sixObservations,
      },
    ])
  ).rows[0].id;
  assert.equal(
    (
      await db.query(
        "SELECT count(*) FROM cms_private.numerical_effects WHERE version_id=$1",
        [sixVersion],
      )
    ).rows[0].count,
    6,
  );
  assert.deepEqual(
    (await db.query("SELECT to_jsonb(r) row FROM playthrough_expenses r")).rows,
    unpaid,
  );
  const principalState = (
    await db.query("SELECT numerical_refresh_state() state")
  ).rows[0].state;
  const principalAssociation = principalState.associations.find(
    (a) => a.table_name === "persona_expenses" && a.column_name === "amount",
  );
  const principalOnly = (
    await db.query("SELECT publish_scenario_source_edition($1) id", [
      {
        contract: "cms-numerical-v1",
        request_id: uuid(960),
        source_version: sixVersion,
        association_revision: principalState.association_revision,
        observations: [
          {
            source_id: principalAssociation.source_id,
            observation_id: uuid(961),
            value_cents: 2350,
            provenance: {
              association_definition: principalAssociation.definition,
            },
          },
        ],
      },
    ])
  ).rows[0].id;
  assert.equal(
    (
      await db.query(
        "SELECT late_fee_amount FROM persona_expenses WHERE version_id=$1",
        [principalOnly],
      )
    ).rows[0].late_fee_amount,
    "3.00",
    "principal refresh does not implicitly refresh a late fee",
  );
  assert.equal(
    (
      await db.query(
        "SELECT count(*) FROM cms_private.numerical_effects WHERE version_id=$1",
        [principalOnly],
      )
    ).rows[0].count,
    1,
  );
  await db.exec("SET test.role='authenticated'; SET test.staff='true'");
  // Staff preflight is still separate; maintenance cannot call staff workflows.
  await db.exec("SET test.staff='false'");
  await assert.rejects(
    () => db.query("SELECT cms_publication_preflight($1)", [right]),
    /Active staff/,
  );
  await assert.rejects(
    () => db.query("SELECT numerical_refresh_state()"),
    /maintenance principal/,
  );
  for (const role of ["anon", "authenticated", "service_role"]) {
    assert.equal(
      (
        await db.query(
          "SELECT has_function_privilege($1,'cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)','EXECUTE') allowed",
          [role],
        )
      ).rows[0].allowed,
      false,
    );
  }
  await db.exec(
    "SET test.role='service_role'; BEGIN ISOLATION LEVEL REPEATABLE READ",
  );
  await assert.rejects(
    () => db.query("SELECT numerical_refresh_state()"),
    /READ COMMITTED/,
  );
  await db.exec("ROLLBACK");
  await db.exec("SET test.role='service_role'");
  assert.equal(
    (await db.query("SELECT publish_scenario_source_edition($1) id", [payload]))
      .rows[0].id,
    published,
    "retry after intervening publications returns original receipt",
  );
  await db.exec("SET test.role='service_role'; SET ROLE service_role");
  assert.ok(
    (await db.query("SELECT numerical_refresh_state() state")).rows[0].state
      .source_version,
  );
  await assert.rejects(
    () => db.query("SELECT * FROM cms_private.numerical_associations"),
    /permission denied/,
  );
  await assert.rejects(
    () => db.query("SELECT cms_publication_preflight($1)", [right]),
    /permission denied/,
  );
  await db.exec(
    "RESET ROLE; SET test.role='authenticated'; SET test.staff='false'; SET ROLE authenticated",
  );
  await assert.rejects(
    () => db.query("SELECT numerical_refresh_state()"),
    /permission denied/,
  );
  await assert.rejects(
    () => db.query("SELECT cms_publication_preflight($1)", [right]),
    /Active staff/,
  );
  await db.exec("RESET ROLE");
  console.log(
    "PASS PostgreSQL/WASM: shared staff/maintenance publication, full graph preservation, no-op copy, retries/stale plans, sticky branch-local overrides/resumption, cleanup, failure rollback, immutable history and authorization",
  );
} catch (e) {
  console.error(e.message, e.where, e.detail);
  process.exitCode = 1;
} finally {
  await db.close();
}
