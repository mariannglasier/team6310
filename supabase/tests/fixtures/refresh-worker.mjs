// Execute the real Edge handler with offline HTTP and real fixture RPC calls.
// No provider or Supabase network connection is made.
import { readFileSync } from "node:fs";
import ts from "../../../frontend/node_modules/typescript/lib/typescript.js";
export async function exerciseRefreshWorker(db) {
  const saved = { Deno: globalThis.Deno, fetch: globalThis.fetch };
  const token = "offline-maintenance-token-".repeat(3);
  const env = {
    SUPABASE_URL: "https://offline.invalid",
    SUPABASE_SERVICE_ROLE_KEY: "offline-service",
    GAME_DATA_REFRESH_TOKEN: token,
  };
  let handler,
    run,
    loseReply = true;
  const requests = [];
  globalThis.Deno = {
    env: { get: (n) => env[n] },
    serve: (h) => {
      handler = h;
    },
  };
  globalThis.fetch = async (url, init = {}) => {
    const href = String(url);
    requests.push(href);
    if (href.startsWith(env.SUPABASE_URL + "/rest/v1/")) {
      const resource = href.split("/rest/v1/")[1],
        body = init.body ? JSON.parse(init.body) : {};
      let result;
      if (resource === "rpc/numerical_refresh_state")
        result = (await db.query("SELECT numerical_refresh_state() state"))
          .rows[0].state;
      else if (resource === "rpc/claim_game_data_refresh_for_policy")
        result = true;
      else if (resource === "rpc/record_provider_observation") {
        await db.query("SELECT record_provider_observation($1,$2,$3)", [
          body.p_request,
          body.p_provider,
          body.p_observation,
        ]);
        result = null;
      } else if (resource === "rpc/publish_scenario_source_edition") {
        result = (
          await db.query("SELECT publish_scenario_source_edition($1) id", [
            body.p_catalog,
          ])
        ).rows[0].id;
        if (loseReply) {
          loseReply = false;
          return Response.json({ code: "XX000" }, { status: 500 });
        }
      } else if (resource.startsWith("game_data_refresh_runs?")) {
        if (init.method === "PATCH") {
          run = { ...run, ...body };
          result = [run];
        } else result = run ? [run] : [];
      } else if (resource.startsWith("jobs?")) {
        const source = new URL(href).searchParams.get("version_id").slice(3);
        result = (
          await db.query(
            "SELECT job_id,soc_code,title,area_code,median_hourly_wage,wage_year,wage_source_url,last_synced_at FROM jobs WHERE version_id=$1",
            [source],
          )
        ).rows;
      } else if (resource.startsWith("rentcast_monthly_zip_cache?"))
        result = [];
      else throw new Error("Unexpected fixture admin operation: " + resource);
      return Response.json(result);
    }
    if (href === "https://api.bls.gov/publicAPI/v2/timeseries/data/") {
      const request = JSON.parse(init.body);
      return Response.json({
        status: "REQUEST_SUCCEEDED",
        Results: {
          series: request.seriesid.map((seriesID) => ({
            seriesID,
            data: seriesID.startsWith("OEUM")
              ? [
                  {
                    period: "A01",
                    year: "2026",
                    value: seriesID.endsWith("08") ? "15.00" : "31200",
                  },
                ]
              : [
                  { period: "M10", year: "2025", value: "100" },
                  { period: "M10", year: "2026", value: "105" },
                ],
          })),
        },
      });
    }
    throw new Error("Offline provider unavailable");
  };
  try {
    const file = new URL(
      "../../functions/refresh-game-data/index.ts",
      import.meta.url,
    );
    const source = readFileSync(file, "utf8").replaceAll(
      '"../_shared/',
      `"${new URL("../../functions/_shared/", import.meta.url).href}`,
    );
    const js = ts.transpileModule(source, {
      compilerOptions: {
        module: ts.ModuleKind.ESNext,
        target: ts.ScriptTarget.ES2022,
      },
    }).outputText;
    await import(
      "data:text/javascript;base64," + Buffer.from(js).toString("base64")
    );
    const invoke = async (dryRun = false, allowFailure = false) => {
      const response = await handler(
        new Request("https://offline.invalid/functions/v1/refresh-game-data", {
          method: "POST",
          headers: { "x-refresh-token": token },
          body: JSON.stringify({ dryRun }),
        }),
      );
      const body = await response.json();
      if (response.status !== 200 && !allowFailure)
        throw new Error("Worker failed: " + JSON.stringify(body));
      return body;
    };
    const dry = await invoke(true);
    if (run !== undefined)
      throw new Error("Dry run persisted maintenance state");
    const failure = await invoke(false, true);
    if (!failure.error || run.status !== "ready")
      throw new Error("Lost publication reply must retain ready retry payload");
    const result = await invoke();
    if (!result.recovered)
      throw new Error("Committed operation was not recovered");
    return { dry, result, requests, run };
  } finally {
    globalThis.Deno = saved.Deno;
    globalThis.fetch = saved.fetch;
  }
}
