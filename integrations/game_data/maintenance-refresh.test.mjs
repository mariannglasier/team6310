import { test } from "node:test";
import assert from "node:assert/strict";
import { hasSubstitutedCpiObservation, maintenancePayload } from "../../supabase/functions/_shared/maintenance-refresh.mjs";
import {
  refreshCatalog,
  refreshWages,
} from "../../supabase/functions/_shared/game-data.mjs";
import catalog from "../../supabase/functions/_shared/game-data-catalog.json" with { type: "json" };
const association = (extra = {}) => ({
  version_id: "edition",
  association_id: "association",
  table_name: "jobs",
  column_name: "median_hourly_wage",
  row_id: "job",
  source_id: "source",
  status: "confirmed",
  overridden: false,
  effective_cents: 1200,
  definition: {
    contract: "numerical-provider-v1",
    kind: "wage",
    soc: "41-2011",
    area: "12060",
  },
  ...extra,
});
const state = (a) => ({
  source_version: "edition",
  association_revision: 1,
  associations: a,
});
const numerical = {
  contract: "numerical-provider-v1",
  calculations: { clothing: { baseline: 60 } },
  wages: [
    {
      socCode: "41-2011",
      areaCode: "12060",
      sourceStatus: "current",
      hourly: 15,
      year: 2026,
      sourceUrl: "https://example.org",
    },
  ],
  values: { clothing: 70 },
  rents: {},
  sources: {},
  observations: {},
  freshness: { clothing: { status: "current" } },
};
test("only explicitly confirmed coordinate-matched observations enter the real payload", () => {
  const projection = maintenancePayload(
    state([association()]),
    numerical,
    "operation",
    () => "observation",
  );
  assert.equal(projection.payload.observations[0].value_cents, 1500);
  assert.equal(projection.plan.publish, true);
  for (const change of [
    { overridden: true },
    { status: "ambiguous" },
    { requires_tax_copy_approval: true },
    {
      definition: {
        contract: "numerical-provider-v1",
        kind: "wage",
        soc: "41-2011",
        area: "99999",
      },
    },
  ])
    assert.equal(
      maintenancePayload(state([association(change)]), numerical, "operation")
        .payload.observations.length,
      0,
    );
  assert.equal(
    maintenancePayload(
      state([association({ effective_cents: 1500 })]),
      numerical,
      "operation",
    ).plan.publish,
    false,
  );
});
test("six-field projection rejects narrative authority and conflicting source identities", () => {
  assert.throws(
    () =>
      maintenancePayload(
        state([association({ column_name: "response_text" })]),
        numerical,
        "operation",
      ),
    /not numerical-refresh/,
  );
  const clothing = association({
    association_id: "price",
    table_name: "scenario_edition_prices",
    column_name: "clothing_cost",
    row_id: "edition",
    definition: {
      contract: "numerical-provider-v1",
      kind: "slot",
      key: "clothing",
      calculation: { baseline: 60 },
    },
  });
  assert.throws(
    () =>
      maintenancePayload(
        state([association(), clothing]),
        numerical,
        "operation",
      ),
    /inconsistent definitions/,
  );
});
test("numerical adapter mode does not enter catalog narrative rendering", async () => {
  const input = structuredClone(catalog);
  for (const c of input.cards) for (const f of c.facts) f.template = null;
  const original = JSON.stringify(input);
  const result = await refreshCatalog(
    input,
    {},
    {
      numericalOnly: true,
      fetcher: async () => {
        throw new Error("offline");
      },
    },
  );
  assert.equal(result.cards, undefined);
  assert.equal(result.catalog, undefined);
  assert.equal(result.startingBalances, undefined);
  assert.equal(JSON.stringify(input), original);
});
test("OEWS results retain SOC and area coordinates, including unavailable observations", async () => {
  const job = {
    soc_code: "41-2011",
    area_code: "12060",
    median_hourly_wage: 12,
    wage_year: 2025,
  };
  const result = await refreshWages(
    async () => {
      throw new Error("offline");
    },
    [job],
    {},
    new Date("2026-11-26"),
  );
  assert.equal(result.wages[0].areaCode, "12060");
  assert.equal(result.wages[0].sourceStatus, "carried_forward");
  assert.equal(
    maintenancePayload(
      state([association()]),
      { ...numerical, wages: result.wages },
      "operation",
    ).payload.observations.length,
    0,
  );
});

test("approved paid-tax calculation preserves the existing refund-minus-fee formula and pins both baselines", () => {
  const inputs = {
    ...numerical,
    values: { "tax:profile": 1000, "tax-fee": 250 },
    freshness: {
      "tax:profile": { status: "current" },
      "tax-fee": { status: "current" },
    },
    calculations: {
      "tax:profile": { amount: 1000 },
      "tax-fee": { amount: 250 },
    },
  };
  const a = association({
    table_name: "choices",
    column_name: "balance_change",
    row_id: "choice",
    effective_cents: 70000,
    tax_copy_approved: true,
    definition: {
      contract: "numerical-provider-v1",
      kind: "tax",
      formula: "refund-minus-fee",
      key: "tax:profile",
      calculation: { refund: { amount: 1000 }, fee: { amount: 250 } },
    },
  });
  assert.equal(
    maintenancePayload(state([a]), inputs, "operation").payload.observations[0]
      .value_cents,
    75000,
  );
  inputs.calculations["tax-fee"].amount = 300;
  assert.equal(
    maintenancePayload(state([a]), inputs, "operation").payload.observations
      .length,
    0,
    "baseline changes require reconfirmation",
  );
});

test("numerical CPI holds the saved value when only a different series is available", async () => {
  const result = await refreshCatalog(catalog, {}, {
    numericalOnly: true,
    fetcher: async (url, init) => {
      if (!String(url).includes("api.bls.gov")) throw new Error("offline");
      const series = JSON.parse(init.body).seriesid.includes("CUUR0000SA0")
        ? [{ seriesID: "CUUR0000SA0", data: [
          { year: "2026", period: "M10", value: "100" },
          { year: "2026", period: "M11", value: "120" },
        ] }]
        : [];
      return Response.json({ status: "REQUEST_SUCCEEDED", Results: { series } });
    },
  });
  const a = association({
    table_name: "scenario_edition_prices", column_name: "clothing_cost",
    row_id: "edition",
    definition: {
      contract: "numerical-provider-v1", kind: "slot", key: "clothing",
      calculation: catalog.bindings.clothing,
    },
  });
  assert.equal(result.values.clothing, undefined);
  assert.equal(maintenancePayload(state([a]), result, "operation").payload.observations.length, 0);
  assert.ok(result.warnings.some(({ source, message }) =>
    source === "clothing" && message.includes("keeping the saved value")));
});

test("an older cached CPI payload cannot replay a substituted series", () => {
  const provenance = {
    association_definition: { calculation: catalog.bindings.clothing },
    freshness: { observationSeries: "CUUR0000SA0" },
  };
  assert.equal(hasSubstitutedCpiObservation({ observations: [{ provenance }] }), true);
  provenance.freshness.observationSeries = catalog.bindings.clothing.series;
  assert.equal(hasSubstitutedCpiObservation({ observations: [{ provenance }] }), false);
});

test("General CPI uses an independent signed anchor and exact cent rounding", () => {
  const general = association({
    table_name: "choices",
    column_name: "balance_change",
    effective_cents: -105,
    definition: {
      contract: "numerical-provider-v1",
      kind: "general-cpi",
      key: "general-cpi",
      calculation: { source: "cpi", series: "CUUR0000SA0" },
    },
    context: { cpi_anchor: { price_cents: -100, index: 100, period: "2026-09" } },
  });
  const input = {
    ...numerical,
    observations: { CUUR0000SA0: [{ period: "2026-10", value: 105.5 }] },
  };
  const run = (a, data = input) =>
    maintenancePayload(state([a]), data, "operation", () => "observation");
  assert.equal(run(general).payload.observations[0].value_cents, -106);
  assert.equal(run({ ...general, effective_cents: -106 }).plan.publish, false);
  assert.equal(run({ ...general, status: "paused" }).payload.observations.length, 0);
  assert.equal(run(general, numerical).payload.observations.length, 0);
  const tuition = {
    ...general,
    definition: {
      ...general.definition,
      key: "general-cpi-SEEB",
      calculation: { source: "cpi", series: "CUUR0000SEEB" },
    },
  };
  assert.equal(run(tuition).payload.observations.length, 0);
  assert.equal(run(tuition, {
    ...input,
    observations: {
      ...input.observations,
      CUUR0000SEEB: [{ period: "2026-10", value: 120 }],
    },
  }).payload.observations[0].value_cents, -120);
  const pending = {
    ...general,
    effective_cents: -100,
    context: { cpi_anchor: { price_cents: -100, index: null, period: null } },
  };
  const first = run(pending);
  assert.equal(first.plan.publish, false);
  assert.equal(first.payload.observations[0].value_cents, -100);
  assert.deepEqual(first.payload.observations[0].provenance.general_cpi, {
    period: "2026-10",
    value: 105.5,
  });
});

test("v2 publication carries the database configuration fingerprint", () => {
  const snapshot = {
    ...state([association()]),
    contract: "cms-numerical-v2",
    configuration_fingerprint: "76b8fd5f65255b2cd0171f387a66e343",
  };
  delete snapshot.association_revision;
  const { payload, plan } = maintenancePayload(snapshot, numerical, "operation", () => "observation");
  assert.equal(plan.configurationFingerprint, snapshot.configuration_fingerprint);
  assert.equal(payload.contract, snapshot.contract);
  assert.equal(payload.configuration_fingerprint, snapshot.configuration_fingerprint);
  assert.equal("association_revision" in payload, false);
  assert.equal(payload.observations[0].value_cents, 1500);
});
