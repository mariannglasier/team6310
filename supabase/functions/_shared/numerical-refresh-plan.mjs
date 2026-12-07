// Pure numerical projection boundary. No catalog narrative or database writes.
export const numericalDestinations = Object.freeze({
  jobs: ["median_hourly_wage"],
  scenario_edition_prices: ["clothing_cost"],
  persona_expenses: ["amount", "late_fee_amount"],
  choices: ["balance_change", "upfront_cost"],
  popup_events: ["balance_change"],
});

// Identity and ownership come from the authorized association inventory, never
// guessed from names, equal amounts, or the presence of a catalog card.
export function numericalRefreshPlan({
  sourceVersion,
  associationRevision,
  configurationFingerprint,
  associations,
  observations,
  effectiveValues,
}) {
  const validConfiguration = configurationFingerprint === undefined
    ? Number.isInteger(associationRevision) && associationRevision >= 0
    : typeof configurationFingerprint === "string" && /^[0-9a-f]{32}$/.test(configurationFingerprint);
  if (!sourceVersion || !validConfiguration)
    throw new Error("Source version and numerical configuration identity required");
  const changes = [],
    blocked = [],
    seen = new Set();
  for (const a of associations) {
    if (!numericalDestinations[a.table]?.includes(a.column))
      throw new Error("Destination is not numerical-refresh owned");
    if (!a.id || !a.rowId || !a.sourceId || a.versionId !== sourceVersion)
      throw new Error("Stable version-bound association identity required");
    const destination = `${a.table}:${a.rowId}:${a.column}`;
    if (seen.has(destination))
      throw new Error("Duplicate destination association");
    seen.add(destination);
    if (a.status !== "confirmed" || a.overridden || a.requiresTaxCopyApproval) {
      blocked.push({
        associationId: a.id,
        reason: a.overridden
          ? "authored_override"
          : a.requiresTaxCopyApproval
            ? "tax_copy_unapproved"
            : "association_unconfirmed",
      });
      continue;
    }
    const observation = observations[a.sourceId];
    if (!observation || observation.valid !== true) {
      blocked.push({ associationId: a.id, reason: "observation_unavailable" });
      continue;
    }
    // Values are exact integer cents, including hourly wages. No floating-point
    // price calculation is performed at this boundary; adapters own calculation.
    if (
      !observation.id ||
      !Number.isSafeInteger(observation.cents) ||
      !Number.isSafeInteger(effectiveValues[destination]) ||
      Math.abs(observation.cents) >= 1_000_000_000_000
    )
      throw new Error("Exact integer cents required");
    if (a.column !== "balance_change" && observation.cents < 0)
      throw new Error("Negative unsigned monetary value");
    if (a.column === "clothing_cost" && observation.cents === 0)
      throw new Error("Positive clothing price required");
    if (observation.cents !== effectiveValues[destination])
      changes.push({
        associationId: a.id,
        table: a.table,
        rowId: a.rowId,
        column: a.column,
        beforeCents: effectiveValues[destination],
        afterCents: observation.cents,
        observationId: observation.id,
      });
  }
  changes.sort((a, b) =>
    `${a.table}:${a.rowId}:${a.column}`.localeCompare(
      `${b.table}:${b.rowId}:${b.column}`,
    ),
  );
  return {
    sourceVersion,
    ...(configurationFingerprint === undefined ? { associationRevision } : { configurationFingerprint }),
    changes,
    blocked,
    publish: changes.length > 0,
  };
}
