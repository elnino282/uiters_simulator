import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { ROLE_METADATA, sameMetadata, validateRoleMetadata } from '../lib/role_metadata.mjs';
import { run } from '../role_metadata.mjs';

function fakeClient(live = []) {
	const calls = [];
	return {
		calls,
		get: async (route) => {
			calls.push(['GET', route]);
			return route === '/applications/@me' ? { id: '1580716894455857164', name: 'UITERS SIMULATOR' } : live;
		},
		post: async () => assert.fail('no POST expected'),
		patch: async () => assert.fail('no PATCH expected'),
		put: async (route, options) => {
			calls.push(['PUT', route, options.body]);
			return options.body;
		},
	};
}

test('the five records fit Discord\'s limits', () => {
	assert.deepEqual(validateRoleMetadata(ROLE_METADATA), []);
	assert.equal(ROLE_METADATA.length, 5);
	assert.deepEqual(validateRoleMetadata([{ key: 'Bad-Key', type: 99, name: '', description: 'x' }]).length, 3);
	assert.match(validateRoleMetadata(Array(6).fill(ROLE_METADATA[0])).join(), /at most 5/);
});

test('the keys match the game server\'s (discord_rules.gd)', () => {
	const gd = readFileSync(new URL('../../../game/scripts/net/discord_rules.gd', import.meta.url), 'utf8');
	const keys = [...gd.matchAll(/^const ROLE_(?:YEAR|GRADUATED|DRL|BEST_ELO|FIRST_PLAYED) := "([a-z_]+)"/gm)].map((m) => m[1]);
	assert.deepEqual(keys.sort(), ROLE_METADATA.map((r) => r.key).sort());
});

test('a dry-run reads and writes nothing', async () => {
	const client = fakeClient([]);
	const lines = [];
	const code = await run([], { client, write: (line) => lines.push(line) });
	assert.equal(code, 2);
	assert.ok(client.calls.every(([method]) => method === 'GET'));
	assert.equal(lines.filter((line) => line.startsWith('CREATE')).length, 5);
	assert.ok(lines.includes('INFO     application: UITERS SIMULATOR'), 'names the application it writes to');
});

test('uses the sign-in application\'s token, never Đậu Đậu\'s DISCORD_BOT_TOKEN', async () => {
	const lines = [];
	const code = await run([], { env: { DISCORD_BOT_TOKEN: 'aaa.bbb.ccc' }, write: (line) => lines.push(line) });
	assert.equal(code, 1);
	assert.match(lines.join('\n'), /ERROR {4}DISCORD_LINK_BOT_TOKEN is not set/);
	assert.ok(!lines.join('\n').includes('aaa.bbb.ccc'));
});

test('--apply writes the list once, and again changes nothing', async () => {
	const client = fakeClient([]);
	assert.equal(await run(['--apply'], { client, write: () => {} }), 0);
	const puts = client.calls.filter(([method]) => method === 'PUT');
	assert.equal(puts.length, 1);
	assert.equal(puts[0][1], '/applications/1580716894455857164/role-connections/metadata');
	assert.deepEqual(puts[0][2], ROLE_METADATA);
	const again = fakeClient(ROLE_METADATA);
	assert.ok(sameMetadata(ROLE_METADATA, ROLE_METADATA));
	assert.equal(await run(['--apply'], { client: again, write: () => {} }), 0);
	assert.equal(again.calls.filter(([method]) => method === 'PUT').length, 0);
});
