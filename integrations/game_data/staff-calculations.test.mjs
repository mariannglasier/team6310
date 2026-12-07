import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { maintenancePayload } from "../../supabase/functions/_shared/maintenance-refresh.mjs";

const file = (path) => new URL(path, import.meta.url);
const catalog = JSON.parse(
  readFileSync(
    file("../../supabase/functions/_shared/game-data-catalog.json"),
    "utf8",
  ),
);
const migration = readFileSync(
  file(
    "../../supabase/migrations/20261126204049_numerical_staff_management.sql",
  ),
  "utf8",
).replaceAll("\r\n", "\n");

test("every generated staff calculation maps to the worker and an independent destination", () => {
  const block = migration
    .split("-- BEGIN GENERATED CALCULATIONS\n")[1]
    .split("\n-- END GENERATED CALCULATIONS")[0];
  const options = JSON.parse(
    block
      .trim()
      .slice("SELECT '".length, -"'::jsonb;".length)
      .replaceAll("''", "'"),
  );
  const tables = {
    balance_change: "choices",
    upfront_cost: "choices",
    amount: "persona_expenses",
    late_fee_amount: "persona_expenses",
    clothing_cost: "scenario_edition_prices",
  };
  const associations = options.map(({ field, definition }, index) => ({
    association_id: `association-${index}`,
    source_id: `source-${index}`,
    version_id: "head",
    table_name: tables[field],
    row_id: `row-${index}`,
    column_name: field,
    status: "confirmed",
    effective_cents: 0,
    definition,
  }));
  const result = maintenancePayload(
    {
      source_version: "head",
      association_revision: 1,
      associations,
    },
    {
      contract: "numerical-provider-v1",
      calculations: catalog.bindings,
      rentProfiles: catalog.rentHouseholds,
      rentZipCodes: catalog.rentZipCodes,
      rents: catalog.provisionalRents,
      values: Object.fromEntries(
        Object.entries(catalog.bindings).map(([key, slot]) => [
          key,
          slot.amount,
        ]),
      ),
      freshness: Object.fromEntries(
        Object.keys(catalog.bindings).map((key) => [
          key,
          { status: "current" },
        ]),
      ),
      sources: {},
    },
    "operation",
  );
  assert.deepEqual(result.blocked, []);
  assert.equal(result.plan.changes.length, options.length);
  assert.ok(
    result.plan.changes.every((change) =>
      change.column === "balance_change"
        ? change.afterCents < 0
        : change.afterCents > 0,
    ),
  );
  assert.ok(options.every((option) => !option.key.startsWith("tax")));
  assert.deepEqual(
    new Set(options.map((option) => option.field)),
    new Set(Object.keys(tables)),
  );
});
