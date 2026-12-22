// The real REST client against a localhost server: a read is retried, a write is sent once, a 429 is waited out.
// Needs @discordjs/rest (npm ci); skipped without it, as the other tests need no package.
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { after, before, describe, it } from 'node:test';
import { applyActions } from '../lib/apply.mjs';
import { createRestClient } from '../lib/discord.mjs';
import { Logger, unknownResult } from '../lib/log.mjs';
import { Redactor } from '../lib/redact.mjs';

const installed = await import('@discordjs/rest').then(() => true, () => false);

describe('createRestClient', { skip: installed ? false : '@discordjs/rest is not installed (npm ci)' }, () => {
	let server;
	let client;
	let requests;
	let answer; // (attempt, response) → void
	before(async () => {
		server = createServer((request, response) => {
			requests.push(`${request.method} ${request.url}`);
			request.resume();
			answer(requests.length, response);
		});
		await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
	});
	after(() => {
		server.closeAllConnections();
		server.close();
	});
	const start = async (reply) => {
		requests = [];
		answer = reply;
		client = await createRestClient('aaa.bbb.ccc', { api: `http://127.0.0.1:${server.address().port}`, timeout: 300 });
	};
	const json = (response, status, body, headers = {}) => response.writeHead(status, { 'Content-Type': 'application/json', ...headers }).end(JSON.stringify(body));

	it('retries a read after a 5xx', async () => {
		await start((attempt, response) => json(response, attempt === 1 ? 502 : 200, { ok: true }));
		assert.deepEqual(await client.get('/guilds/1'), { ok: true });
		assert.deepEqual(requests, ['GET /v10/guilds/1', 'GET /v10/guilds/1']);
	});

	it('sends a write once when Discord answers 5xx or not at all, and calls the result unknown', async () => {
		for (const method of ['post', 'put', 'patch']) {
			await start((attempt, response) => json(response, 502, {}));
			await assert.rejects(client[method]('/guilds/1/roles', { body: {} }), (error) => error.status === 502 && unknownResult(error));
			assert.equal(requests.length, 1, method);
			await start(() => {}); // no answer: the client's timeout
			await assert.rejects(client[method]('/guilds/1/roles', { body: {} }), unknownResult);
			assert.equal(requests.length, 1, method);
		}
	});

	it('waits out a 429 on a write', async () => {
		await start((attempt, response) => (attempt === 1
			? json(response, 429, { message: 'You are being rate limited.', retry_after: 0.05, global: false }, { 'Retry-After': '0.05', 'X-RateLimit-Scope': 'user' })
			: json(response, 200, { id: '1' })));
		assert.deepEqual(await client.post('/guilds/1/roles', { body: {} }), { id: '1' });
		assert.equal(requests.length, 2);
	});

	it('stops an apply on an unknown result and names the refused field of a 400', async () => {
		const lines = [];
		const action = { key: 'role_x', gate: 'apply', label: 'role X', method: 'post', route: () => '/guilds/1/roles', body: () => ({}), records: true };
		const apply = () => applyActions([action, action], { apply: true }, { client, logger: new Logger(new Redactor(), (line) => lines.push(line)), saved: { ids: {}, created: [] } });
		await start((attempt, response) => json(response, 503, {}));
		assert.equal((await apply()).failed, action);
		assert.equal(requests.length, 1);
		assert.match(lines[0], /ERROR {4}role X: HTTP 503.*unknown result.*run the dry-run first/);
		await start((attempt, response) => json(response, 400, { code: 50035, message: 'Invalid Form Body', errors: { name: { _errors: [{ code: 'BASE_TYPE_MAX_LENGTH', message: 'Must be 100 or fewer in length.' }] } } }));
		await apply();
		assert.match(lines[1], /ERROR {4}role X: HTTP 400 code 50035 Invalid Form Body \(name: Must be 100 or fewer in length\.\); stopped here/);
	});
});
