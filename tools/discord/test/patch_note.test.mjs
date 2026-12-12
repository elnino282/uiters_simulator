// patch_note.mjs: the player-facing embed, refusing notes about code, the ledger (one note per SHA) and failures that
// never leak the URL.
import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { run } from '../patch_note.mjs';
import { buildPayload, notesProblem, sendWebhook } from '../lib/patch_note.mjs';

const SHA = 'a'.repeat(40);
const URL = 'https://discord.com/api/webhooks/123456789012345678/secretWebhookToken_abcdefghij-0123';
const BRANDING = { name: 'Đậu Đậu', color: '#0954d3', footer: 'UITERS SIMULATOR · Đậu Đậu', site_url: 'https://uiters.vinci-048.tech' };
const NOTES = '• **Huy hiệu Discord:** bật trong Cài đặt để nhận vai trò theo tiến độ trong game.\n';

function notesFile(text = NOTES) {
	const path = join(mkdtempSync(join(tmpdir(), 'uiters-notes-')), 'notes.md');
	writeFileSync(path, text);
	return path;
}

function response(status, body) {
	return { ok: status >= 200 && status < 300, status, text: async () => JSON.stringify(body) };
}

async function note(argv, { fetchImpl, env = { DISCORD_PATCH_WEBHOOK_URL: URL }, ledgerPath } = {}) {
	const lines = [];
	const code = await run(argv, { env, write: (line) => lines.push(line), fetch: fetchImpl, now: Date.parse('2026-12-11T10:00:00Z'), ledgerPath });
	return { code, out: lines.join('\n') };
}

describe('payload', () => {
	it('is the greeting and the notes only, with the brand footer and no pings', () => {
		const payload = buildPayload({ notes: NOTES, branding: BRANDING, now: Date.parse('2026-12-11T10:00:00Z') });
		const [embed] = payload.embeds;
		assert.deepEqual(payload.allowed_mentions, { parse: [] });
		assert.equal(embed.title, 'Bản cập nhật 11/12/2026');
		assert.equal(embed.description, `Đậu Đậu vừa mang bản mới lên server, vào chơi thử nha! 🌱\n\n**Có gì mới**\n${NOTES.trim()}`);
		assert.equal(embed.footer.text, 'UITERS SIMULATOR · Đậu Đậu');
		assert.equal(embed.color, 0x0954d3);
	});

	it('refuses notes longer than an embed', () => {
		assert.throws(() => buildPayload({ notes: 'x'.repeat(5000), branding: BRANDING }), /too long/);
	});

	it('refuses empty notes and notes that name code', () => {
		assert.match(notesProblem('  \n'), /empty/);
		assert.match(notesProblem('• Sửa bóng rổ (#288)'), /pull request number/);
		assert.match(notesProblem('• Huy hiệu (PD-107)'), /decision ID/);
		assert.match(notesProblem('• Bản 73f57bb9'), /commit hash/);
		assert.equal(notesProblem(NOTES), null);
		assert.equal(notesProblem('• Leo lên hạng #1 bảng xếp hạng Bida'), null);
	});
});

describe('run', () => {
	it('does nothing, successfully, when the webhook is not configured', async () => {
		let called = false;
		const result = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile()], { env: {}, fetchImpl: () => { called = true; } });
		assert.equal(result.code, 0);
		assert.match(result.out, /WARNING  patch note not sent: DISCORD_PATCH_WEBHOOK_URL is not set/);
		assert.equal(called, false);
	});

	it('posts the notes once per SHA and records it', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const requests = [];
		const fetchImpl = async (url, init) => {
			requests.push({ url, body: JSON.parse(init.body) });
			return response(200, { id: '999' });
		};
		const first = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile()], { fetchImpl, ledgerPath });
		assert.equal(first.code, 0, first.out);
		assert.equal(requests.length, 1);
		assert.equal(requests[0].url, `${URL}?wait=true`);
		assert.deepEqual(requests[0].body.allowed_mentions, { parse: [] });
		assert.ok(!JSON.stringify(requests[0].body).includes('aaaaaaa'), 'the commit is posted');
		assert.equal(statSync(ledgerPath).mode & 0o777, 0o600);
		assert.equal(JSON.parse(readFileSync(ledgerPath, 'utf8')).sent[SHA].message_id, '999');

		const second = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile()], { fetchImpl, ledgerPath });
		assert.equal(second.code, 0);
		assert.equal(requests.length, 1, 'sent twice for one SHA');
		assert.match(second.out, /SKIP {5}patch note for aaaaaaa was already sent/);
	});

	it('fails without leaking the URL and without recording the SHA', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const fetchImpl = async () => response(401, { message: `Invalid Webhook Token ${URL}`, code: 50027 });
		const result = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile()], { fetchImpl, ledgerPath });
		assert.equal(result.code, 1);
		assert.match(result.out, /ERROR {4}patch note not sent: HTTP 401 code 50027/);
		assert.ok(!result.out.includes('secretWebhookToken'), result.out);
		assert.ok(!existsSync(ledgerPath));
	});

	it('rejects a malformed webhook URL without printing it', async () => {
		const result = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile()], { env: { DISCORD_PATCH_WEBHOOK_URL: 'https://example.com/hook/secret-value' } });
		assert.equal(result.code, 1);
		assert.ok(!result.out.includes('secret-value'));
	});

	it('posts nothing without notes', async () => {
		let called = false;
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const result = await note(['--version', 'v1', '--sha', SHA], { fetchImpl: () => { called = true; }, ledgerPath });
		assert.equal(result.code, 0);
		assert.match(result.out, /SKIP {5}no --notes/);
		assert.equal(called, false);
	});

	it('refuses notes that mention a pull request, before sending', async () => {
		let called = false;
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const result = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile('• Discord tool (#288)')], { fetchImpl: () => { called = true; }, ledgerPath });
		assert.equal(result.code, 1);
		assert.match(result.out, /ERROR {4}patch note not sent: the notes mention a pull request number/);
		assert.equal(called, false);
		assert.ok(!existsSync(ledgerPath));
	});

	it('prints the payload on a dry-run', async () => {
		const ledgerPath = join(mkdtempSync(join(tmpdir(), 'uiters-ledger-')), 'ledger.json');
		const result = await note(['--version', 'v1', '--sha', SHA, '--notes', notesFile(), '--dry-run'], { ledgerPath });
		assert.equal(result.code, 0);
		assert.match(result.out, /Huy hiệu Discord/);
		assert.match(result.out, /dry-run: nothing sent/);
	});

	it('waits out one short 429', async () => {
		let calls = 0;
		const fetchImpl = async () => (++calls === 1 ? response(429, { retry_after: 0.01 }) : response(200, { id: '1' }));
		const id = await sendWebhook(URL, { content: 'x' }, fetchImpl, async () => {});
		assert.equal(id, '1');
		assert.equal(calls, 2);
	});
});
