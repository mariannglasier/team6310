import { listAcsGeographies, refreshFactSource } from "../_shared/scenario-fact-source.mjs";

const headers = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers });

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response(null, { status: 204, headers });
  if (request.method !== "POST") return reply({ error: "Use POST" }, 405);
  const authorization = request.headers.get("authorization");
  if (!authorization?.startsWith("Bearer ")) return reply({ error: "Staff access required" }, 401);
  const url = Deno.env.get("SUPABASE_URL");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !service || !anon) return reply({ error: "Fact preview is unavailable" }, 503);
  let input;
  try {
    input = JSON.parse(await request.text());
    if (input?.operation === "acs-geographies") {
      if (input.state !== undefined &&
          (typeof input.state !== "string" || !/^[0-9]{2}$/.test(input.state)))
        return reply({ error: "Select a Census state" }, 400);
    } else if (!input || typeof input.template !== "string" || input.template.length > 20000 ||
        !input.source || JSON.stringify(input.source).length > 2048)
      return reply({ error: "Enter a fact source and template" }, 400);
  } catch {
    return reply({ error: "Invalid fact preview request" }, 400);
  }
  const rpc = (name: string, body: unknown, admin = false) => fetch(url + "/rest/v1/rpc/" + name, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: admin ? service : anon,
      Authorization: admin ? "Bearer " + service : authorization },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(12000),
  });
  if (input.operation === "acs-geographies") {
    try {
      const staff = await rpc("is_cac_staff", {});
      if (!staff.ok || await staff.json() !== true) return reply({ error: "Staff access required" }, 403);
      const options = await listAcsGeographies(input.state, { CENSUS_API_KEY: Deno.env.get("CENSUS_API_KEY") });
      return reply({ options });
    } catch {
      return reply({ error: "Census locations are unavailable" }, 503);
    }
  }
  const preview = () => rpc("cms_preview_fact_template", { p_source: input.source, p_template: input.template });
  try {
    const first = await preview();
    if (!first.ok) {
      const failure = await first.json();
      return failure.code === "42501" || first.status === 401 || first.status === 403
        ? reply({ error: "Staff access required" }, 403)
        : reply({ error: "Check the fact source settings and template keywords" }, 400);
    }
    const cached = await first.json();
    if (cached || input.source.kind === "cac") return reply({ resolved: cached });
    const env = Object.fromEntries(["CENSUS_API_KEY", "BLS_API_KEY", "EIA_API_KEY"].map(
      (name) => [name, Deno.env.get(name)],
    ));
    await refreshFactSource(input.source, env, async (name: string, body: unknown) => {
      if (!(await rpc(name, body, true)).ok) throw new Error("Unable to cache source");
    });
    const refreshed = await preview();
    if (!refreshed.ok) throw new Error("Unable to read preview");
    return reply({ resolved: await refreshed.json() });
  } catch {
    return reply({ resolved: null });
  }
});
