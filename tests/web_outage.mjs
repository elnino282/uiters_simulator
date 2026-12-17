// Run by test_web_outage.py against the generated Worker. No Cloudflare account or network.
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';

const { default: worker } = await import(pathToFileURL(process.argv[2]));
const visit = (path = '/', options) => worker.fetch(new Request('https://uiters.test' + path, options));

for (const status of [200, 302, 304, 403, 404, 429]) {
	const origin = new Response(null, { status });
	globalThis.fetch = async () => origin;
	assert.equal(await visit(), origin);
}

const unavailable = new Response('Bad gateway', { status: 502 });
globalThis.fetch = async () => unavailable;
for (const path of ['/ws', '/api/auth/discord/callback', '/healthz', '/index.v1.wasm', '/privacy.html']) {
	assert.equal(await visit(path), unavailable);
}
assert.equal(await visit('/', { method: 'POST' }), unavailable);
assert.equal(await visit('/', { method: 'HEAD' }), unavailable);
assert.equal(await visit('/', { headers: { Upgrade: 'websocket' } }), unavailable);

for (const status of [500, 502, 503, 504, 530]) {
	globalThis.fetch = async () => new Response(null, { status });
	const response = await visit('/index.html?source=invite');
	assert.equal(response.status, 503);
	assert.equal(response.headers.get('Cache-Control'), 'no-store');
	assert.match(response.headers.get('Content-Type'), /text\/html.*utf-8/);
	const page = await response.text();
	assert.match(page, /Chưa thể vào trường/);
	assert.match(page, /Thử lại/);
	assert.match(page, /data:image\/png;base64,/);
}

globalThis.fetch = async () => { throw new Error('offline'); };
assert.equal((await visit()).status, 503);

// Simulate an origin that never sends headers, without waiting ten seconds.
globalThis.setTimeout = callback => queueMicrotask(callback);
globalThis.fetch = (_, { signal }) => new Promise((resolve, reject) => {
	signal.addEventListener('abort', () => reject(signal.reason));
});
assert.equal((await visit()).status, 503);
