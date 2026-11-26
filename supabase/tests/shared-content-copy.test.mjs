// Disposable PostgreSQL/WASM only; never connects to Supabase or an existing DB.
// PGLITE_MODULE=/tmp/cac-refresh-test-deps/node_modules/@electric-sql/pglite/dist/index.js node supabase/tests/shared-content-copy.test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
const { PGlite } = await import(
  process.env.PGLITE_MODULE || "@electric-sql/pglite"
);
const db = new PGlite();
const read = (p) => readFileSync(new URL(p, import.meta.url), "utf8");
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
 CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY);
 CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$ SELECT '${uuid(1)}'::uuid $$;
 CREATE FUNCTION auth.role() RETURNS text LANGUAGE sql AS $$ SELECT coalesce(current_setting('test.role',true),'authenticated') $$;
 CREATE FUNCTION public.is_cac_staff() RETURNS boolean LANGUAGE sql AS $$ SELECT current_setting('test.staff',true)='true' $$;
 SET test.staff='true'; INSERT INTO auth.users VALUES('${uuid(1)}');`);
  const selected = ["content_versions", "categories", ...tables];
  for (const t of selected) {
    const cols = ref.columns
      .filter((c) => c.table === t)
      .map(
        (c) =>
          `${c.name} ${c.type}${c.generated ? ` GENERATED ALWAYS AS (${c.default}) STORED` : c.default ? ` DEFAULT ${c.default}` : ""}`,
      );
    await db.exec(`CREATE TABLE public.${t} (${cols.join(",")})`);
    for (const c of ref.constraints.filter(
      (c) => c.table === t && c.type === "p",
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
  const request = uuid(300);
  const target = (
    await db.query("SELECT cms_create_draft($1,'Graph copy',$2) AS id", [
      ids.content_versions,
      request,
    ])
  ).rows[0].id;
  assert.equal(
    (
      await db.query("SELECT cms_create_draft($1,'Graph copy',$2) AS id", [
        ids.content_versions,
        request,
      ])
    ).rows[0].id,
    target,
  );
  const mapping = new Map(
    (
      await db.query(
        "SELECT source_id,draft_id FROM cms_private.lineage WHERE version_id=$1",
        [target],
      )
    ).rows.map((r) => [r.source_id, r.draft_id]),
  );
  mapping.set(ids.content_versions, target);
  for (const t of tables) {
    const sourceRows = (
      await db.query(
        `SELECT to_jsonb(r) AS row FROM ${t} r WHERE version_id=$1`,
        [ids.content_versions],
      )
    ).rows.map((x) => x.row);
    const copiedRows = (
      await db.query(
        `SELECT to_jsonb(r) AS row FROM ${t} r WHERE version_id=$1`,
        [target],
      )
    ).rows.map((x) => x.row);
    const columns = new Set(["version_id", idCol[t]].filter(Boolean));
    for (const c of ref.constraints.filter(
      (c) => c.table === t && c.type === "f",
    )) {
      const m = c.definition.match(/FOREIGN KEY \((\w+)\)/);
      if (m) columns.add(m[1]);
    }
    for (const a of sourceRows)
      for (const c of columns) if (mapping.has(a[c])) a[c] = mapping.get(a[c]);
    const canonical = (x) =>
      Array.isArray(x)
        ? x.map(canonical)
        : x && typeof x === "object"
          ? Object.fromEntries(
              Object.keys(x)
                .sort()
                .map((k) => [k, canonical(x[k])]),
            )
          : x;
    const stable = (rows) =>
      rows.map((r) => JSON.stringify(canonical(r))).sort();
    assert.deepEqual(
      stable(copiedRows),
      stable(sourceRows),
      `${t}: complete field-level preservation`,
    );
  }
  assert.equal(
    original,
    JSON.stringify(
      (
        await db.query(
          "SELECT to_jsonb(p) AS row FROM personas p WHERE version_id=$1",
          [ids.content_versions],
        )
      ).rows,
    ),
  );
  await db.exec(
    "CREATE TABLE unreviewed_content(version_id uuid REFERENCES content_versions(version_id))",
  );
  const before = (await db.query("SELECT count(*) FROM content_versions"))
    .rows[0].count;
  await assert.rejects(
    () =>
      db.query("SELECT cms_create_draft($1,'Extension denied',$2)", [
        ids.content_versions,
        uuid(399),
      ]),
    /COPY-EXTENSION/,
  );
  assert.equal(
    (await db.query("SELECT count(*) FROM content_versions")).rows[0].count,
    before,
    "failure rolls back allocated draft",
  );
  await db.exec("SET test.staff='false'");
  await assert.rejects(
    () =>
      db.query("SELECT cms_create_draft($1,'Denied',$2)", [
        ids.content_versions,
        uuid(301),
      ]),
    /Active staff/,
  );
  for (const role of ["anon", "authenticated", "service_role"])
    assert.equal(
      (
        await db.query(
          "SELECT has_function_privilege($1,'cms_private.copy_content_graph(uuid,uuid,jsonb)','EXECUTE') AS allowed",
          [role],
        )
      ).rows[0].allowed,
      false,
    );
  console.log(
    "PASS PostgreSQL/WASM: 12-table field/FK preservation, custom disabled metadata, generated income, historical source, retry and authorization",
  );
} finally {
  await db.close();
}
