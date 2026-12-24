// Run by test_play_proxy.py against deploy/play/_worker.js. No Cloudflare account or network.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const source = await readFile(process.argv[2], 'utf8');
const { default: worker } = await import('data:text/javascript,' + encodeURIComponent(source));
const GAME = 'https://uiters.vinci-048.tech';
const answer = { status: 101 };
let sent = [];
globalThis.fetch = async request => { sent.push(request); return answer; };
// Node's Request drops the Upgrade header, so this stands in for Cloudflare's.
globalThis.Request = class {
	constructor(url, from = {}) { this.url = url; this.method = from.method ?? 'GET'; this.headers = new Headers(from.headers); }
};
const visit = (path, headers = {}) => worker.fetch(new Request('https://play.test' + path, { headers }));

for (const headers of [{ Upgrade: 'websocket' }, { Upgrade: 'WebSocket', Origin: GAME }]) {
	sent = [];
	assert.equal(await visit('/ws?x=1', headers), answer);
	assert.equal(sent.length, 1);
	assert.equal(sent[0].url, GAME + '/ws');
	assert.equal(sent[0].headers.get('Upgrade'), headers.Upgrade);
	assert.equal(sent[0].headers.get('Origin'), headers.Origin ?? null);
}

sent = [];
for (const origin of ['https://evil.test', 'null', '', 'http://uiters.vinci-048.tech', GAME + '.evil.test']) {
	assert.equal((await visit('/ws', { Upgrade: 'websocket', Origin: origin })).status, 403);
}
assert.equal((await visit('/ws')).status, 426);
for (const path of ['/', '/index.html', '/ws/', '/healthz/game', '/api/admin/login']) {
	assert.equal((await visit(path, { Upgrade: 'websocket' })).status, 404);
}
assert.equal(sent.length, 0);
