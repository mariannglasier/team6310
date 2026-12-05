import { electricityBill, monthlyCpi } from "./game-data.mjs";

async function requestJson(url, options) {
  const response = await fetch(url, { ...options, signal: AbortSignal.timeout(10000) });
  if (!response.ok) throw new Error("Fact source unavailable");
  return response.json();
}

const sandySprings = { state: "13", place: "68516" };

function censusUrl(year, env, variables, geography, state) {
  const url = new URL("https://api.census.gov/data/" + year + "/acs/acs5");
  url.searchParams.set("get", variables.join(","));
  url.searchParams.set("for", geography);
  if (state) url.searchParams.set("in", "state:" + state);
  const key = env.CENSUS_API_KEY?.trim();
  if (key) url.searchParams.set("key", key);
  return url;
}

export async function listAcsGeographies(state, env, now = new Date()) {
  if (state !== undefined && (typeof state !== "string" || !/^[0-9]{2}$/.test(state)))
    throw new Error("Invalid Census state code");
  for (let year = now.getUTCFullYear() - 1; year >= now.getUTCFullYear() - 3; year--) {
    try {
      const [columns, ...rows] = await requestJson(censusUrl(
        year, env, ["NAME"], state === undefined ? "state:*" : "place:*", state,
      ));
      const nameIndex = columns.indexOf("NAME");
      const stateIndex = columns.indexOf("state");
      const codeIndex = state === undefined ? stateIndex : columns.indexOf("place");
      if (nameIndex < 0 || stateIndex < 0 || codeIndex < 0 || !rows.length)
        throw new Error("Invalid Census geography list");
      const codePattern = state === undefined ? /^[0-9]{2}$/ : /^[0-9]{5}$/;
      const options = rows.map((row) => {
        const code = row[codeIndex];
        const name = row[nameIndex];
        if (typeof name !== "string" || !name.trim() || !codePattern.test(code) ||
            (state !== undefined && row[stateIndex] !== state))
          throw new Error("Invalid Census geography");
        return { code, name };
      });
      return options.sort((first, second) => first.name.localeCompare(second.name));
    } catch {
      // The most recent release may not be available yet.
    }
  }
  throw new Error("Census geography list unavailable");
}

async function fetchAcs(source, env, now) {
  const geography = source.geography ?? sandySprings;
  if (typeof geography.state !== "string" || !/^[0-9]{2}$/.test(geography.state) ||
      typeof geography.place !== "string" || !/^[0-9]{5}$/.test(geography.place))
    throw new Error("Invalid Census place");
  const estimates = (indices) => indices.map((index) =>
    source.table + "_" + String(index).padStart(3, "0") + "E");
  const numerator = estimates(source.numerator);
  const denominator = estimates(source.denominator);
  const subtract = estimates(source.subtract);
  const variables = [...new Set([...numerator, ...denominator, ...subtract]
    .flatMap((cell) => [cell, cell.replace(/E$/, "M")]))];
  for (let year = now.getUTCFullYear() - 1; year >= now.getUTCFullYear() - 3; year--) {
    try {
      const raw = {};
      let geographyName;
      for (let offset = 0; offset < variables.length; offset += 40) {
        const batch = variables.slice(offset, offset + 40);
        const [columns, row, ...additional] = await requestJson(censusUrl(
          year, env, ["NAME", ...batch], "place:" + geography.place, geography.state,
        ));
        if (!Array.isArray(columns) || !Array.isArray(row) || columns.length !== row.length || additional.length)
          throw new Error("Invalid ACS response");
        const cells = Object.fromEntries(columns.map((column, index) => [column, row[index]]));
        if (cells.state !== geography.state || cells.place !== geography.place ||
            typeof cells.NAME !== "string" || !cells.NAME.trim() ||
            (geographyName !== undefined && cells.NAME !== geographyName))
          throw new Error("Invalid ACS geography");
        geographyName = cells.NAME;
        for (const cell of batch) {
          const value = cells[cell];
          if (typeof value !== "string" || !value.trim() || !Number.isFinite(Number(value)) ||
              Number(value) < 0 || (!source.average && !Number.isInteger(Number(value))))
            throw new Error("Invalid ACS cell");
          raw[cell] = Number(value);
        }
      }
      const sum = (cells) => cells.reduce((total, cell) => total + raw[cell], 0);
      const top = sum(numerator);
      const bottom = source.average ? null : sum(denominator) - sum(subtract);
      if (source.average ? top <= 0 || top > 20 : bottom <= 0 || top > bottom)
        throw new Error("Invalid ACS metric");
      return { year, value: source.average ? top : 100 * top / bottom,
        evidence: { table: source.table, numerator: top, denominator: bottom, cells: raw, geography: geographyName, ...geography } };
    } catch {
      // Try the previous release when this release does not have usable cells.
    }
  }
  throw new Error("ACS observation unavailable for these cells");
}

export async function refreshFactSource(source, env, rpc, now = new Date()) {
  if (source.kind === "cac") return;
  if (source.kind === "acs") {
    const result = await fetchAcs(source, env, now);
    await rpc("record_acs_fact_reading", {
      p_source: source, p_year: result.year, p_value: result.value, p_evidence: result.evidence,
    });
    return;
  }
  const observation = { checkedAt: now.toISOString() };
  if (source.kind === "cpi") {
    const body = await requestJson("https://api.bls.gov/publicAPI/v2/timeseries/data/", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        seriesid: [source.series], startyear: String(now.getUTCFullYear() - 2),
        endyear: String(now.getUTCFullYear()),
        ...(env.BLS_API_KEY ? { registrationkey: env.BLS_API_KEY } : {}),
      }),
    });
    const series = body.Results?.series?.find((row) => row.seriesID === source.series);
    if (body.status !== "REQUEST_SUCCEEDED" || !series) throw new Error("CPI observation unavailable");
    observation.observations = { [source.series]: monthlyCpi(series.data) };
  } else if (source.kind === "eia") {
    if (!env.EIA_API_KEY) throw new Error("Electricity observations unavailable");
    const url = new URL("https://api.eia.gov/v2/electricity/retail-sales/data/");
    url.search = new URLSearchParams({
      api_key: env.EIA_API_KEY, frequency: "monthly", "data[0]": "revenue", "data[1]": "customers",
      "facets[stateid][]": "GA", "facets[sectorid][]": "RES", "sort[0][column]": "period",
      "sort[0][direction]": "desc", length: "1",
    }).toString();
    const row = (await requestJson(url)).response?.data?.[0] ?? {};
    observation.sources = { electricity: { amount: electricityBill(row), period: row.period } };
  } else {
    throw new Error("Unknown fact source");
  }
  await rpc("record_provider_observation", {
    p_request: crypto.randomUUID(), p_provider: "simulation-numerical-v1", p_observation: observation,
  });
}
