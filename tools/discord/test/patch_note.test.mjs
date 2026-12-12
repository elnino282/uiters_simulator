// patch_note.mjs: parsing merges, the embed, the ledger (one note per SHA) and failures that never leak the URL.
import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readFileSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { run } from '../patch_note.mjs';
import { FIELD, RECORD, buildPayload, parseChanges, sendWebhook } from '../lib/patch_note.mjs';

const SHA = 'a'.repeat(40);
const PREV = 'b'.repeat(40);
const URL = 'https://discord.com/api/webhooks/123456789012345678/secretWebhookToken_abcdefghij-0123';
const BRANDING = { name: 'Đậu Đậu', color: '#0954d3', site_url: 'https://uiters.vinci-048.tech' };
const LOG = [
	['c1', 'Merge pull request #267 from elnino282/claude/p2-8c-faster-entry', 'Faster entry and an uninterrupted first-quest ending\n\nmore text'],
	['c2', 'Merge remote-tracking branch \'origin/main\' into claude/x', ''],
	['c3', 'Fix the pool cue (#280)', ''],
	['c4', 'Plain commit on main', ''],
].map((fields) => fields.join(FIELD)).join(RECORD) + RECORD;

function response(status, body) {
	return { ok: status >= 200 && status < 300, status, text: async () => JSON.stringify(body) };
}

async function note(argv, { fetchImpl, env = { DISCORD_PATCH_WEBHOOK_URL: URL }, ledgerPath } = {}) {
	const lines = [];
	const gitCalls = [];
	const git = (args) => {
		gitCalls.push(args);
		if (args[0] === 'merge-base') {
			if (args[2] !== PREV) throw new Error('not an ancestor');
			return '';
		}
		return LOG;
	};
	const code = await run(argv, { env, write: (line) => lines.push(line), fetch: fetchImpl, git, now: Date.parse('2026-12-11T10:00:00Z'), ledgerPath });
	return { code, out: lines.join('\n'), gitCalls };
}

describe('changes and payload', () => {
	it('lists merged and squashed pull requests only', () => {
		assert.deepEqual(parseChanges(LOG).map(({ number, title }) => ({ number, title })), [
			{ number: 267, title: 'Faster entry and an uninterrupted first-quest ending' },
			{ number: 280, title: 'Fix the pool cue' },
		]);
	});

	it('pings nobody and stays inside the embed limits with many changes', () => {
		const changes = Array.from({ length: 400 }, (_, i) => ({ number: i, title: `A rather long pull request title number ${i} with words` }));
		const payload = buildPayload({ version: 'v', sha: SHA, changes, notes: 'Lời mở đầu', branding: BRANDING });
		const [embed] = payload.embeds;
		assert.deepEqual(payload.allowed_mentions, { parse: [] });
		assert.ok(embed.description.length <= 4096);
		assert.match(embed.description, /^Lời mở đầu\n\n\*\*Có gì mới\*\*/);
		assert.match(embed.description, /• … và \d+ thay đổi khác$/);
		assert.equal(embed.color, 0x0954d3);
		assert.equal(embed.footer.text, `release v · ${SHA.slice(0, 7)}`);
	});
});

describe('run', () => {
	it('does nothing, successfully, when the webhook is not configured', async () => {
		let called = false;
		const result = await note(['--version', 'v1', '--sha', SHA], { env: {}, fetchImpl: () => { called = true; } });
		assert.equal(result.code, 0);
		assert.match(result.out, /WARNING  patch note not sent: DISCORD_PATCH_WEBHOOK_URL is not set/);
		assert.equal(called, false);
	});

	it('posts once per SHA, from the previous release, and records it', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const requests = [];
		const fetchImpl = async (url, init) => {
			requests.push({ url, body: JSON.parse(init.body) });
			return response(200, { id: '999' });
		};
		const first = await note(['--version', 'v1', '--sha', SHA, '--prev-sha', PREV], { fetchImpl, ledgerPath });
		assert.equal(first.code, 0, first.out);
		assert.equal(requests.length, 1);
		assert.equal(requests[0].url, `${URL}?wait=true`);
		assert.deepEqual(requests[0].body.allowed_mentions, { parse: [] });
		assert.ok(first.gitCalls.some((args) => args.includes(`${PREV}..${SHA}`)));
		assert.equal(statSync(ledgerPath).mode & 0o777, 0o600);
		assert.equal(JSON.parse(readFileSync(ledgerPath, 'utf8')).sent[SHA].message_id, '999');

		const second = await note(['--version', 'v1', '--sha', SHA, '--prev-sha', PREV], { fetchImpl, ledgerPath });
		assert.equal(second.code, 0);
		assert.equal(requests.length, 1, 'sent twice for one SHA');
		assert.match(second.out, /SKIP {5}patch note for aaaaaaa was already sent/);
	});

	it('fails without leaking the URL and without recording the SHA', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const fetchImpl = async () => response(401, { message: `Invalid Webhook Token ${URL}`, code: 50027 });
		const result = await note(['--version', 'v1', '--sha', SHA, '--prev-sha', PREV], { fetchImpl, ledgerPath });
		assert.equal(result.code, 1);
		assert.match(result.out, /ERROR {4}patch note not sent: HTTP 401 code 50027/);
		assert.ok(!result.out.includes('secretWebhookToken'), result.out);
		assert.ok(!existsSync(ledgerPath));
	});

	it('rejects a malformed webhook URL without printing it', async () => {
		const result = await note(['--version', 'v1', '--sha', SHA], { env: { DISCORD_PATCH_WEBHOOK_URL: 'https://example.com/hook/secret-value' } });
		assert.equal(result.code, 1);
		assert.ok(!result.out.includes('secret-value'));
	});

	it('falls back to the last 10 changes when the previous release is unknown', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const result = await note(['--version', 'v1', '--sha', SHA, '--dry-run'], { ledgerPath });
		assert.equal(result.code, 0);
		assert.match(result.out, /WARNING  no earlier release to compare with/);
		assert.ok(result.gitCalls.some((args) => args.includes('-n')));
	});

	it('waits out one short 429', async () => {
		let calls = 0;
		const fetchImpl = async () => (++calls === 1 ? response(429, { retry_after: 0.01 }) : response(200, { id: '1' }));
		const id = await sendWebhook(URL, { content: 'x' }, fetchImpl, async () => {});
		assert.equal(id, '1');
		assert.equal(calls, 2);
	});
});
