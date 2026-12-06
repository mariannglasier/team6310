import assert from "node:assert/strict";
import test from "node:test";
import { listAcsGeographies, refreshFactSource } from "../../supabase/functions/_shared/scenario-fact-source.mjs";

test("ACS lists states and places and resolves the selected place", async (t) => {
  const original = globalThis.fetch;
  t.after(() => { globalThis.fetch = original; });
  const urls = [];
  globalThis.fetch = async (request) => {
    const url = new URL(request);
    urls.push(url);
    assert.equal(url.hostname, "api.census.gov");
    assert.equal(url.pathname, "/data/2025/acs/acs5");
    if (url.searchParams.get("for") === "state:*") {
      return Response.json([["NAME", "state"], ["Georgia", "13"], ["Alabama", "01"]]);
    }
    assert.equal(url.searchParams.get("in"), "state:13");
    if (url.searchParams.get("for") === "place:*") {
      return Response.json([["NAME", "state", "place"], ["Atlanta city, Georgia", "13", "04000"]]);
    }
    assert.equal(url.searchParams.get("for"), "place:04000");
    return Response.json([
      ["NAME", "state", "place", "B25070_007E", "B25070_007M", "B25070_001E", "B25070_001M"],
      ["Atlanta city, Georgia", "13", "04000", "4", "1", "10", "2"],
    ]);
  };
  const now = new Date("2026-12-05T00:00:00Z");
  assert.deepEqual(await listAcsGeographies(undefined, {}, now), [
    { code: "01", name: "Alabama" }, { code: "13", name: "Georgia" },
  ]);
  assert.deepEqual(await listAcsGeographies("13", {}, now), [{ code: "04000", name: "Atlanta city, Georgia" }]);
  const source = { kind: "acs", table: "B25070", numerator: [7], denominator: [1],
    subtract: [], average: false, geography: { state: "13", place: "04000" } };
  const calls = [];
  await refreshFactSource(source, {}, async (...args) => { calls.push(args); }, now);
  assert.equal(calls[0][0], "record_acs_fact_reading");
  assert.deepEqual(calls[0][1].p_source, source);
  assert.equal(calls[0][1].p_value, 40);
  assert.equal(calls[0][1].p_evidence.geography, "Atlanta city, Georgia");
  assert.equal(urls.length, 3);
});
