// Keep the staff SQL menu synchronized with the worker's committed calculation catalog.
import { readFileSync, writeFileSync } from "node:fs";

const catalog = JSON.parse(
  readFileSync(
    new URL(
      "../supabase/functions/_shared/game-data-catalog.json",
      import.meta.url,
    ),
  ),
);
const migration = new URL(
  "../supabase/migrations/20261126204049_numerical_staff_management.sql",
  import.meta.url,
);
const options = [];
const factSources = [];
const add = (field, key, label, definition, metadata = {}) => {
  options.push({
    field,
    key,
    label,
    definition: { contract: "numerical-provider-v1", ...definition },
    ...metadata,
  });
};
const slot = (field, key, label, sign = 1) => {
  const calculation = catalog.bindings[key];
  if (!calculation || calculation.amount <= 0) return;
  add(
    field,
    key,
    label,
    { kind: "slot", key, calculation, ...(sign < 0 ? { sign } : {}) },
    {
      provider:
        calculation.source === "eia"
          ? "EIA residential electricity"
          : "BLS Consumer Price Index",
      ...(calculation.source === "cpi"
        ? {
            baseline: calculation.amount,
            baseline_period: calculation.baselinePeriod,
            series: calculation.series,
          }
        : {}),
    },
  );
};
slot("clothing_cost", "clothing", "Interview apparel");
for (const [profile, household] of Object.entries(catalog.rentHouseholds)) {
  add(
    "amount",
    "rent:" + profile,
    `Rent profile · ${household.bedrooms} bedroom(s), ${household.share * 100}% share (${profile})`,
    {
      kind: "rent",
      profile,
      calculation: { zipCodes: catalog.rentZipCodes, household },
    },
    { provider: "RentCast" },
  );
}
for (const card of catalog.cards) {
  const fact = card.facts.find((fact) => fact.role === "general");
  if (fact && /^(acs:|cpi:|eia:)/.test(fact.semantic_key)) {
    factSources.push({ key: fact.semantic_key, card: card.key });
  }
  if (card.bill) {
    if (card.bill.source !== "rentcast")
      slot("amount", card.key + ":bill", card.title);
    slot("late_fee_amount", card.key + ":fee", card.title + " late fee");
  }
  if (card.key === "D005") continue;
  for (const choice of card.choices) {
    const key = card.key + "-" + choice.key;
    // The compiled catalog keys ordinary prices by the original choice key.
    const binding = catalog.bindings[key] ? key : choice.key;
    slot("balance_change", binding, card.title + " · " + choice.text, -1);
    slot("upfront_cost", binding, card.title + " · " + choice.text);
  }
}
const seen = new Set();
for (const option of options) {
  const id = option.field + "/" + option.key;
  if (seen.has(id)) throw new Error("Duplicate staff calculation " + id);
  seen.add(id);
}
const body = (
  "[\n" +
  options.map((option) => "  " + JSON.stringify(option)).join(",\n") +
  "\n]"
).replaceAll("'", "''");
const input = readFileSync(migration, "utf8");
const output = input
  .replace(
    /-- BEGIN GENERATED CALCULATIONS\n[\s\S]*?-- END GENERATED CALCULATIONS/,
    () =>
      `-- BEGIN GENERATED CALCULATIONS\n SELECT '${body}'::jsonb;\n-- END GENERATED CALCULATIONS`,
  )
  .replace(
    /-- BEGIN GENERATED FACT SOURCES\n[\s\S]*?-- END GENERATED FACT SOURCES/,
    () =>
      `-- BEGIN GENERATED FACT SOURCES\n SELECT '${JSON.stringify(factSources)}'::jsonb;\n-- END GENERATED FACT SOURCES`,
  );
if (input === output) {
  if (!input.includes(` SELECT '${body}'::jsonb;`))
    throw new Error("Missing calculation block");
} else if (process.argv.includes("--check")) {
  throw new Error(
    "Staff calculation migration is out of sync with the worker catalog",
  );
} else {
  writeFileSync(migration, output);
}
