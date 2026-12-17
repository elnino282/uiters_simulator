// Run by test_web_outage.py against the generated Worker. No Cloudflare account or network.
import assert from 'node:assert/strict';
import { pathToFileURL } from 'node:url';
import { runInNewContext } from 'node:vm';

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
	assert.doesNotMatch(page, /Thử lại|<button/);
	assert.match(response.headers.get('Content-Security-Policy'), /connect-src 'self'/);
	assert.match(page, /data:image\/png;base64,/);
}

globalThis.fetch = async () => { throw new Error('offline'); };
const offline = await visit();
assert.equal(offline.status, 503);

// Exercise the actual inline script with a simulated browser clock and a new release.
const script = (await offline.text()).split('<script>')[1].split('</script>')[0];
const href = 'https://uiters.test/#match=ABC123';
const timers = new Map();
let reloads = 0;
let origin;
runInNewContext(script, {
	AbortController,
	location: { href, protocol: 'https:', reload: () => reloads++ },
	setTimeout(callback, delay) { timers.set(callback, delay); return callback; },
	clearTimeout(callback) { timers.delete(callback); },
	fetch(url, options) { return origin(url, options); },
});
async function poll() {
	assert.equal(timers.size, 1);
	const [callback, delay] = timers.entries().next().value;
	assert.equal(delay, 10000);
	timers.delete(callback);
	await callback();
}

origin = async () => { throw new Error('Network offline'); };
await poll();
origin = async () => new Response('Bad gateway', { status: 502 });
await poll();
origin = async () => new Response('ok');
await poll(); // A 200 without the game is not ready.
let packStatus = 503;
const probes = [];
origin = async (url, options) => {
	probes.push([url, options.method || 'GET', options.cache]);
	if (url === '/healthz') return new Response('ok');
	if (url === href) return new Response('const GODOT_CONFIG = {"executable":"index.release-2"};');
	return new Response(null, { status: url.endsWith('.pck') ? packStatus : 200 });
};
await poll();
assert.equal(reloads, 0);
assert.deepEqual(probes, [
	['/healthz', 'GET', 'no-store'], [href, 'GET', 'no-store'],
	...['js', 'wasm', 'pck'].map(ext => ['/index.release-2.' + ext, 'HEAD', 'no-store']),
]);
packStatus = 200;
await poll();
assert.equal(reloads, 1);
assert.equal(timers.size, 0);

// Simulate an origin that never sends headers, without waiting ten seconds.
globalThis.setTimeout = callback => queueMicrotask(callback);
globalThis.fetch = (_, { signal }) => new Promise((resolve, reject) => {
	signal.addEventListener('abort', () => reject(signal.reason));
});
assert.equal((await visit()).status, 503);
