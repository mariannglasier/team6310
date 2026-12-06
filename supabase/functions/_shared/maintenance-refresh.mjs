import { numericalRefreshPlan } from "./numerical-refresh-plan.mjs";
// Connect provider calculations to explicitly confirmed database associations.
// Catalog keys identify approved formulas only; they never identify destination
// rows or authorize a write. SQL repeats ownership and exact-cent validation.
const canonical = (value) =>
  JSON.stringify(
    value && typeof value === "object" && !Array.isArray(value)
      ? Object.fromEntries(
          Object.keys(value)
            .sort()
            .map((k) => [k, JSON.parse(canonical(value[k] ?? null))]),
        )
      : Array.isArray(value)
        ? value.map((v) => JSON.parse(canonical(v ?? null)))
        : value,
  );
function isSubstitutedCpi(definition, freshness) {
  const calculation = definition?.formula === "refund-minus-fee"
    ? definition.calculation?.refund
    : definition?.calculation;
  const actual = freshness?.observationSeries;
  return calculation?.source === "cpi" && actual && actual !== calculation.series;
}

// Older ready plans may contain an all-items fallback for a different series.
export function hasSubstitutedCpiObservation(payload) {
  return payload?.observations?.some(({ provenance }) =>
    isSubstitutedCpi(provenance?.association_definition, provenance?.freshness)
  ) ?? false;
}

// Compare decimal index points as integers so half-cent results agree with SQL numeric.
function generalCpiCents(anchor, latest) {
  const decimal = (value) => {
    const [significand, exponent = "0"] = String(value).split("e");
    const [whole, fraction = ""] = significand.split(".");
    return [BigInt(whole + fraction), Number(exponent) - fraction.length];
  };
  const price = BigInt(anchor.price_cents);
  if (anchor.index == null) return Number(price);
  const [current, currentExponent] = decimal(latest);
  const [baseline, baselineExponent] = decimal(anchor.index);
  const exponent = currentExponent - baselineExponent;
  const numerator = (price < 0n ? -price : price) * current * 10n ** BigInt(Math.max(exponent, 0));
  const denominator = baseline * 10n ** BigInt(Math.max(-exponent, 0));
  const rounded = (numerator * 2n + denominator) / (denominator * 2n);
  return Number(price < 0n ? -rounded : rounded);
}

export function maintenancePayload(
  state,
  numerical,
  requestId,
  id = () => crypto.randomUUID(),
) {
  const observations = new Map();
  const blocked = [];
  for (const a of state.associations) {
    if (
      a.status !== "confirmed" ||
      a.overridden ||
      a.requires_tax_copy_approval
    ) {
      blocked.push(a.association_id);
      continue;
    }
    const d = a.definition;
    if (d.kind === "general-cpi") {
      const anchor = a.context?.cpi_anchor;
      const reading = numerical.observations?.[d.calculation?.series]?.[0];
      if (!anchor || !Number.isSafeInteger(anchor.price_cents) ||
          !Number.isFinite(reading?.value) || reading.value <= 0 ||
          (anchor.index != null && (!Number.isFinite(anchor.index) || anchor.index <= 0 ||
            reading.period < anchor.period))) {
        blocked.push(a.association_id);
        continue;
      }
      const cents = generalCpiCents(anchor, reading.value);
      if (!Number.isSafeInteger(cents) || Math.abs(cents) >= 1_000_000_000_000 ||
          (a.column_name !== "balance_change" && cents < 0) ||
          (a.column_name === "clothing_cost" && cents === 0)) {
        blocked.push(a.association_id);
        continue;
      }
      if (observations.has(a.source_id))
        throw new Error("General CPI connections require independent source identities");
      observations.set(a.source_id, {
        observation_id: id(),
        source_id: a.source_id,
        value_cents: cents,
        provenance: {
          association_definition: d,
          provider: "bls-cpi",
          period: reading.period,
          general_cpi: { period: reading.period, value: reading.value },
        },
      });
      continue;
    }
    const calculation =
      d.kind === "rent"
        ? {
            zipCodes: numerical.rentZipCodes,
            household: numerical.rentProfiles?.[d.profile],
          }
        : d.kind === "wage"
          ? {}
          : d.kind === "tax" && d.formula === "refund-minus-fee"
            ? {
                refund: numerical.calculations?.[d.key],
                fee: numerical.calculations?.["tax-fee"],
              }
            : numerical.calculations?.[d.key];
    if (
      d.contract !== numerical.contract ||
      canonical(d.calculation ?? {}) !== canonical(calculation ?? null)
    ) {
      blocked.push(a.association_id);
      continue;
    }
    let value, provenance;
    if (d.kind === "wage") {
      const wage = numerical.wages.find(
        (w) =>
          w.socCode === d.soc &&
          w.areaCode === d.area &&
          w.sourceStatus === "current",
      );
      if (wage) {
        value = wage.hourly;
        provenance = {
          provider: "bls-oews",
          soc: d.soc,
          area: d.area,
          period: wage.year,
          source_url: wage.sourceUrl,
          source_observation: wage.sourceObservation,
        };
      }
    } else if (d.kind === "rent") {
      value = numerical.rents[d.profile];
      provenance = {
        provider: "rentcast",
        profile: d.profile,
        observation: numerical.sources.rentcast,
      };
    } else if (d.kind === "slot" || d.kind === "tax") {
      if (
        numerical.freshness[d.key]?.status === "current" &&
        !isSubstitutedCpi(d, numerical.freshness[d.key])
      ) {
        value = numerical.values[d.key];
        if (d.kind === "tax" && d.formula === "refund-minus-fee") {
          value =
            numerical.freshness["tax-fee"]?.status === "current"
              ? (Math.round(value * 100) -
                  Math.round(numerical.values["tax-fee"] * 100)) /
                100
              : undefined;
        }
        provenance = {
          provider: "approved-formula",
          key: d.key,
          freshness: numerical.freshness[d.key],
          observations: numerical.observations,
          electricity: numerical.sources.electricity,
        };
      }
    }
    if (!Number.isFinite(value)) {
      blocked.push(a.association_id);
      continue;
    }
    const cents = Math.round(value * 100) * (d.sign ?? 1);
    if (!Number.isSafeInteger(cents))
      throw new Error("Invalid exact-cent observation");
    const entry = {
      source_id: a.source_id,
      value_cents: cents,
      provenance: JSON.parse(
        JSON.stringify({ ...provenance, association_definition: d }),
      ),
    };
    const previous = observations.get(a.source_id);
    if (
      previous &&
      JSON.stringify({ ...previous, observation_id: undefined }) !==
        JSON.stringify(entry)
    )
      throw new Error("Source identity has inconsistent definitions");
    if (!previous)
      observations.set(a.source_id, { ...entry, observation_id: id() });
  }
  const plan = numericalRefreshPlan({
    sourceVersion: state.source_version,
    ...(state.contract === "cms-numerical-v2"
      ? { configurationFingerprint: state.configuration_fingerprint }
      : { associationRevision: state.association_revision }),
    associations: state.associations.map((a) => ({
      id: a.association_id,
      versionId: a.version_id,
      rowId: a.row_id,
      sourceId: a.source_id,
      table: a.table_name,
      column: a.column_name,
      status: a.status,
      overridden: a.overridden,
      requiresTaxCopyApproval: a.requires_tax_copy_approval,
    })),
    observations: Object.fromEntries(
      [...observations].map(([key, o]) => [
        key,
        { id: o.observation_id, cents: o.value_cents, valid: true },
      ]),
    ),
    effectiveValues: Object.fromEntries(
      state.associations.map((a) => [
        `${a.table_name}:${a.row_id}:${a.column_name}`,
        a.effective_cents,
      ]),
    ),
  });
  return {
    plan,
    payload: {
      ...(state.contract === "cms-numerical-v2"
        ? { contract: state.contract, configuration_fingerprint: state.configuration_fingerprint }
        : { contract: "cms-numerical-v1", association_revision: state.association_revision }),
      request_id: requestId,
      source_version: state.source_version,
      observations: [...observations.values()].sort((a, b) =>
        a.source_id.localeCompare(b.source_id),
      ),
    },
    blocked,
  };
}
