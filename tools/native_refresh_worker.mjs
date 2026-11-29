// Real handler + real local Auth/PostgREST/SQL. External providers are offline.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import ts from '../frontend/node_modules/typescript/lib/typescript.js';
const context = JSON.parse(readFileSync(process.env.CAC_NATIVE_CONTEXT, 'utf8'));
assert.match(context.api, /^http:\/\/127\.0\.0\.1:\d+$/);
const actualFetch = globalThis.fetch;
const token = crypto.randomUUID().repeat(2);
const env = { SUPABASE_URL: context.api, SUPABASE_SERVICE_ROLE_KEY: context.service_key, GAME_DATA_REFRESH_TOKEN: token };
let handler, loseReply = true;
globalThis.Deno = { env: { get: (n) => env[n] }, serve: (h) => { handler = h; } };
globalThis.fetch = async (url, init = {}) => {
  const href = String(url);
  if (href.startsWith(context.api + '/rest/v1/')) {
    const response = await actualFetch(url, init);
    if (href.endsWith('/rpc/publish_scenario_source_edition') && response.ok && loseReply) {
      loseReply = false;
      await response.text();
      return Response.json({ code: 'XX000' }, { status: 500 });
    }
    return response;
  }
  if (href === 'https://api.bls.gov/publicAPI/v2/timeseries/data/') {
    const request = JSON.parse(init.body);
    return Response.json({ status: 'REQUEST_SUCCEEDED', Results: { series: request.seriesid.map((seriesID) => ({ seriesID, data: seriesID.startsWith('OEUM') ? [{ period: 'A01', year: '2026', value: seriesID.endsWith('08') ? '27.00' : '56160' }] : [{ period: 'M10', year: '2025', value: '100' }, { period: 'M10', year: '2026', value: '105' }] })) } });
  }
  throw new Error('External requests disabled by native fixture');
};
const source = readFileSync(new URL('../supabase/functions/refresh-game-data/index.ts', import.meta.url), 'utf8').replaceAll('"../_shared/', '"' + new URL('../supabase/functions/_shared/', import.meta.url).href);
const js = ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.ESNext, target: ts.ScriptTarget.ES2022 } }).outputText;
await import('data:text/javascript;base64,' + Buffer.from(js).toString('base64'));
async function invoke(dryRun) {
  const response = await handler(new Request('http://offline.invalid/refresh-game-data', { method: 'POST', headers: { 'x-refresh-token': token }, body: JSON.stringify({ dryRun }) }));
  return { status: response.status, body: await response.json() };
}
assert.equal((await invoke(true)).body.status, 'ready');
const first = await invoke(false);
assert.equal(first.status, 500, JSON.stringify(first.body));
const recovered = await invoke(false);
assert.equal(recovered.status, 200, JSON.stringify(recovered.body));
assert.equal(recovered.body.status, 'published');
assert.equal(recovered.body.recovered, true);
console.log('PASS native worker: real handler/API publication, lost response and exact receipt recovery; providers mocked');
