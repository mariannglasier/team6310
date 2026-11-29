import assert from "node:assert/strict";
import { test } from "node:test";
import { numericalRefreshPlan } from "../../supabase/functions/_shared/numerical-refresh-plan.mjs";
const association = {
  id: "slot",
  rowId: "expense",
  versionId: "branch-A",
  sourceId: "observation-slot",
  table: "persona_expenses",
  column: "amount",
  status: "confirmed",
  overridden: false,
};
const input = () => ({
  sourceVersion: "branch-A",
  associationRevision: 1,
  associations: [{ ...association }],
  observations: {
    "observation-slot": { id: "obs-1", valid: true, cents: 1250 },
  },
  effectiveValues: { "persona_expenses:expense:amount": 1000 },
});
test("only confirmed exact numerical deltas are projected; no narrative payload", () => {
  const p = numericalRefreshPlan(input());
  assert.equal(p.publish, true);
  assert.equal(p.changes[0].afterCents, 1250);
  assert.equal(p.changes[0].column, "amount");
  assert.equal("cards" in p, false);
});
test("unchanged effective values record no publication request", () => {
  const x = input();
  x.effectiveValues["persona_expenses:expense:amount"] = 1250;
  assert.equal(numericalRefreshPlan(x).publish, false);
});
test("unconfirmed, overridden and tax-copy blocked slots cannot write", () => {
  for (const patch of [
    { status: "ambiguous" },
    { overridden: true },
    { requiresTaxCopyApproval: true },
  ]) {
    const x = input();
    Object.assign(x.associations[0], patch);
    assert.equal(numericalRefreshPlan(x).changes.length, 0);
    assert.equal(numericalRefreshPlan(x).blocked.length, 1);
  }
});
test("branch-local override does not suppress an independent sibling input", () => {
  const a = input();
  a.associations[0].overridden = true;
  assert.equal(numericalRefreshPlan(a).publish, false);
  const b = input();
  b.sourceVersion = "branch-B";
  b.associations[0].versionId = "branch-B";
  assert.equal(numericalRefreshPlan(b).publish, true);
});
test("names, titles, narrative fields, balances, generated gross and old versions grant no authority", () => {
  for (const [table, column] of [
    ["personas", "general_starting_balance"],
    ["choices", "response_text"],
    ["jobs", "weekly_gross_income"],
    ["jobs", "hours_per_week"],
  ]) {
    const x = input();
    Object.assign(x.associations[0], { table, column });
    assert.throws(() => numericalRefreshPlan(x), /not numerical/);
  }
  const x = input();
  x.associations[0].versionId = "old";
  assert.throws(() => numericalRefreshPlan(x), /version-bound/);
});
test("duplicate targets and fractional cents fail closed", () => {
  const x = input();
  x.associations.push({ ...association, id: "another" });
  assert.throws(() => numericalRefreshPlan(x), /Duplicate/);
  const y = input();
  y.observations["observation-slot"].cents = 10.1;
  assert.throws(() => numericalRefreshPlan(y), /Exact integer/);
});
