import catalog from "../_shared/game-data-catalog.json" with { type: "json" };
import { hasSubstitutedCpiObservation, maintenancePayload } from "../_shared/maintenance-refresh.mjs";
import { refreshCatalog } from "../_shared/game-data.mjs";
import { refreshFactSource } from "../_shared/scenario-fact-source.mjs";
import { fetchCensusFacts } from "../_shared/census-facts.mjs";

const headers = { "Content-Type": "application/json" };
const reply = (value: unknown, status = 200) =>
  new Response(JSON.stringify(value), { status, headers });
async function authorized(request: Request) {
  const expected = Deno.env.get("GAME_DATA_REFRESH_TOKEN");
  const supplied = request.headers.get("x-refresh-token") ?? "";
  if (supplied.length < 32 || supplied.length > 1024) return false;
  if (!expected || expected.length < 32) return authorizedByVault(supplied);
  const encode = new TextEncoder();
  const left = new Uint8Array(
    await crypto.subtle.digest("SHA-256", encode.encode(expected)),
  );
  const right = new Uint8Array(
    await crypto.subtle.digest("SHA-256", encode.encode(supplied)),
  );
  const matches =
    left.reduce(
      (difference, byte, index) => difference | (byte ^ right[index]),
      0,
    ) === 0;
  return matches || authorizedByVault(supplied);
}

async function authorizedByVault(token: string) {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return false;
  try {
    const response = await fetch(
      `${url}/rest/v1/rpc/verify_game_data_refresh_token`,
      {
        method: "POST",
        headers: { ...headers, apikey: key, Authorization: `Bearer ${key}` },
        body: JSON.stringify({ p_token: token }),
        signal: AbortSignal.timeout(10000),
      },
    );
    return response.ok && (await response.json()) === true;
  } catch {
    return false;
  }
}

async function refresh(request: Request, retryStale: boolean): Promise<Response> {
  if (request.method !== "POST") return reply({ error: "Use POST" }, 405);
  if (!(await authorized(request)))
    return reply({ error: "Maintenance authentication required" }, 401);
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key)
    return reply({ error: "Supabase runtime credentials unavailable" }, 503);
  const admin = async (resource: string, method = "GET", body?: unknown) => {
    const response = await fetch(`${url}/rest/v1/${resource}`, {
      method,
      headers: {
        ...headers,
        apikey: key,
        Authorization: `Bearer ${key}`,
        Prefer: "return=representation",
      },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(20000),
    });
    if (!response.ok) {
      const failure = await response.json().catch(() => ({}));
      throw Object.assign(new Error("Unable to persist source refresh"), {
        code: failure.code,
      });
    }
    return response.status === 204 ? null : response.json();
  };
  const period = new Date().toISOString().slice(0, 7);
  const row = `game_data_refresh_runs?period=eq.${period}`;
  let claimed = false;
  const retryRequest = retryStale ? request.clone() : null;
  try {
    const raw = await request.text();
    if (raw.length > 1024) return reply({ error: "Request too large" }, 413);
    const body = raw ? JSON.parse(raw) : {};
    if (body.operation === "census-status")
      return reply({
        censusKeyConfigured: Boolean(Deno.env.get("CENSUS_API_KEY")),
      });
    if (body.dryRun !== undefined && typeof body.dryRun !== "boolean")
      return reply({ error: "dryRun must be boolean" }, 400);
    const dryRun = body.dryRun !== false;
    if (body.operation === "census-facts") {
      let census;
      try {
        census = await fetchCensusFacts({
          CENSUS_API_KEY: Deno.env.get("CENSUS_API_KEY"),
        });
      } catch (error) {
        return reply(
          {
            status: "blocked",
            error:
              "Census facts unavailable. Check the configured Census key and annual release availability.",
            diagnostics:
              error instanceof Error && "diagnostics" in error
                ? error.diagnostics
                : [],
          },
          424,
        );
      }
      // Census observations are not permission to rewrite authored facts.
      if (!dryRun)
        await admin("rpc/record_provider_observation", "POST", {
          p_request: crypto.randomUUID(),
          p_provider: "census-acs",
          p_observation: census,
        });
      return reply({
        status: dryRun ? "ready" : "observed",
        period: census.period,
        publication: "Authored fact presentation is preserved",
      });
    }
    const state = await admin("rpc/numerical_refresh_state", "POST", {});
    const configuration = state.contract === "cms-numerical-v2"
      ? (/^[0-9a-f]{32}$/.test(state.configuration_fingerprint)
        ? state.configuration_fingerprint : null)
      : (state.contract === "cms-numerical-v1" && Number.isSafeInteger(state.association_revision)
        ? state.association_revision : null);
    if (configuration === null)
      return reply({ error: "Unsupported numerical refresh contract" }, 503);
    const previous = (await admin(`${row}&select=*`))[0];
    const policy = `${state.contract}:${state.source_version}:${configuration}`;
    if (previous?.status === "published" && previous.result?.policy === policy)
      return reply({
        status: "unchanged",
        versionId: previous.published_version,
      });
    if (!dryRun) {
      claimed = await admin("rpc/claim_game_data_refresh_for_policy", "POST", {
        p_period: period,
        p_policy: policy,
      });
      if (!claimed) return reply({ error: "Another refresh is running" }, 409);
    }
    if (
      !dryRun &&
      previous?.status === "ready" &&
      previous.result?.projection?.payload?.contract === state.contract &&
      !hasSubstitutedCpiObservation(previous.result.projection.payload)
    ) {
      // Recover the exact committed operation even if its publication advanced
      // the head before the HTTP reply/status update was lost.
      try {
        const saved = previous.result;
        await admin("rpc/record_provider_observation", "POST", {
          p_request: saved.projection.payload.request_id,
          p_provider: "simulation-numerical-v1",
          p_observation: saved.numerical,
        });
        const versionId = await admin(
          "rpc/publish_scenario_source_edition",
          "POST",
          { p_catalog: saved.projection.payload },
        );
        await admin(row, "PATCH", {
          status: "published",
          published_version: versionId,
          ...(state.contract === "cms-numerical-v2" ? { result: { policy: saved.policy } } : {}),
        });
        return reply({
          status:
            versionId === saved.projection.payload.source_version
              ? "unchanged"
              : "published",
          versionId,
          recovered: true,
        });
      } catch (error) {
        if (
          !(error instanceof Error) ||
          !("code" in error) ||
          error.code !== "40001"
        )
          throw error;
        // A stale uncommitted plan is discarded; observations remain evidence.
      }
    }
    const jobs = await admin(
      `jobs?version_id=eq.${state.source_version}&select=job_id,soc_code,title,area_code,median_hourly_wage,wage_year,wage_source_url,last_synced_at`,
    );
    // The authored year stays immutable; freshness comes from accepted source
    // observations along this edition's ancestry, including no-op checks.
    for (const job of jobs) {
      job.wage_year = Math.max(
        job.wage_year,
        ...state.associations
          .filter(
            (a: { row_id: string; minimum_wage_year: number | null }) =>
              a.row_id === job.job_id,
          )
          .map(
            (a: { minimum_wage_year: number | null }) =>
              a.minimum_wage_year ?? 0,
          ),
      );
    }
    const env = Object.fromEntries(
      ["BLS_API_KEY", "EIA_API_KEY", "RENTCAST_API_KEY", "CENSUS_API_KEY"].map(
        (name) => [name, Deno.env.get(name)],
      ),
    );
    const factSources = state.fact_sources ?? [];
    const zipCacheRows = await admin(
      `rentcast_monthly_zip_cache?period=eq.${period}&select=zip_code,cache`,
    );
    // A ready result is bound to the source head and association revision. Its
    // exact payload (including operation/observation IDs) survives a lost reply.
    const reusable =
      previous?.status === "ready" &&
      previous.result?.policy === policy &&
      previous.result?.projection?.payload?.contract === state.contract &&
      !hasSubstitutedCpiObservation(previous.result.projection?.payload);
    const numerical = reusable
      ? previous.result.numerical
      : await refreshCatalog(catalog, env, {
          numericalOnly: true,
          cpiSeries: [
            ...state.associations
              .filter((a: { definition?: { kind?: string; calculation?: { series?: string } } }) =>
                a.definition?.kind === "general-cpi" &&
                /^CUUR0000[A-Z0-9]+$/.test(a.definition.calculation?.series ?? ""))
              .map((a: { definition: { calculation: { series: string } } }) =>
                a.definition.calculation.series),
            ...factSources.filter((source: { kind: string }) => source.kind === "cpi")
              .map((source: { series: string }) => source.series),
          ],
          jobs,
          rentcastZipCache: Object.fromEntries(
            zipCacheRows
              .filter((r: { cache: unknown }) => r.cache)
              .map((r: { zip_code: string; cache: unknown }) => [
                r.zip_code,
                r.cache,
              ]),
          ),
          rentcastAttemptedZips: zipCacheRows.map(
            (r: { zip_code: string }) => r.zip_code,
          ),
          beforeRentcast: (zipCode: string) =>
            dryRun
              ? false
              : admin("rpc/claim_rentcast_zip_request", "POST", {
                  p_period: period,
                  p_zip_code: zipCode,
                }),
          saveRentcast: (zipCode: string, value: unknown) =>
            admin(
              `rentcast_monthly_zip_cache?period=eq.${period}&zip_code=eq.${zipCode}`,
              "PATCH",
              { cache: value },
            ),
        });
    const projection = reusable
      ? previous.result.projection
      : maintenancePayload(state, numerical, crypto.randomUUID());
    if (dryRun)
      return reply({
        status: "ready",
        dryRun,
        observations: projection.payload.observations.length,
        blocked: projection.blocked,
        warnings: numerical.warnings,
      });
    if (!reusable) {
      for (const source of factSources) {
        if (source.kind !== "acs") continue;
        try {
          await refreshFactSource(source, env, (name: string, payload: unknown) =>
            admin("rpc/" + name, "POST", payload));
        } catch {
          numerical.warnings.push({ source: "acs-fact", message: "An ACS fact observation was unavailable." });
        }
      }
    }
    const saved = {
      policy,
      catalog: { refreshPolicy: policy },
      numerical,
      projection,
    };
    await admin(row, "PATCH", { status: "ready", result: saved });
    await admin("rpc/record_provider_observation", "POST", {
      p_request: projection.payload.request_id,
      p_provider: "simulation-numerical-v1",
      p_observation: numerical,
    });
    const versionId = await admin(
      "rpc/publish_scenario_source_edition",
      "POST",
      { p_catalog: projection.payload },
    );
    await admin(row, "PATCH", {
      status: "published",
      published_version: versionId,
      ...(state.contract === "cms-numerical-v2" ? { result: { policy } } : {}),
    });
    return reply({
      status: versionId === state.source_version ? "unchanged" : "published",
      versionId,
      blocked: projection.blocked,
      warnings: numerical.warnings,
    });
  } catch (error) {
    if (claimed) await admin(row, "PATCH", { status: "ready" }).catch(() => {});
    if (retryRequest && claimed && error instanceof Error && "code" in error && error.code === "40001")
      return refresh(retryRequest, false);
    return reply(
      {
        error:
          "Source refresh could not complete. Check the private refresh record and function logs.",
      },
      500,
    );
  }
}

Deno.serve((request) => refresh(request, true));
