// Patch notes: the team's player-facing "what's new" → one Đậu Đậu embed, which can mention the opt-in notification
// role and be published to following servers. Pure functions, the two HTTP calls, plus the ledger that keeps one note
// per commit SHA and per text. The note says what is new for players only: no pull request titles or numbers, decision IDs,
// release names or commit hashes (the owner's rule).
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { writeJson } from './apply.mjs';

const EMBED_DESCRIPTION = 4096;
const EMBED_TOTAL = 6000;
const GREETING = 'Đậu Đậu vừa mang bản mới lên server, vào chơi thử nha! 🌱';
const CODE_REFERENCES = [
	[/(^|[^\w&])#\d{2,}\b/, 'a pull request number (#123)'],
	[/\bPD-\d+\b/, 'a decision ID (PD-123)'],
	[/\b(?=[0-9a-f]*\d)(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b/, 'a commit hash'],
];

/** Why the notes cannot be posted (empty, or naming code), or null when they can. */
export function notesProblem(notes) {
	const text = (notes ?? '').trim();
	if (!text) return 'the notes are empty';
	for (const [pattern, what] of CODE_REFERENCES) if (pattern.test(text)) return `the notes mention ${what}; write for players`;
	return null;
}

function dateIn(timeZone, instant) {
	return new Intl.DateTimeFormat('vi-VN', { timeZone, day: '2-digit', month: '2-digit', year: 'numeric' }).format(new Date(instant));
}

/**
 * The webhook payload: the greeting, then the notes under "Có gì mới". With `pingRoleId` the message mentions that one
 * role (the opt-in notification role) and allowed_mentions lets through that role only; without it nobody is pinged.
 */
export function buildPayload({ notes, branding, now = Date.now(), timeZone = 'Asia/Ho_Chi_Minh', pingRoleId = null }) {
	const description = `${GREETING}\n\n**Có gì mới**\n${notes.trim()}`;
	if (description.length > EMBED_DESCRIPTION) throw new Error(`the notes are too long (${description.length} of ${EMBED_DESCRIPTION} characters)`);
	const embed = {
		author: { name: branding.name },
		title: `Bản cập nhật ${dateIn(timeZone, now)}`,
		url: branding.site_url,
		description,
		color: parseInt(branding.color.slice(1), 16),
		footer: { text: branding.footer },
		timestamp: new Date(now).toISOString(),
	};
	const total = embed.author.name.length + embed.title.length + embed.description.length + embed.footer.text.length;
	if (total > EMBED_TOTAL) throw new Error(`embed too long (${total} characters)`);
	if (pingRoleId) return { username: branding.name, content: `<@&${pingRoleId}>`, embeds: [embed], allowed_mentions: { parse: [], roles: [pingRoleId] } };
	return { username: branding.name, embeds: [embed], allowed_mentions: { parse: [] } };
}

/** The Discord ID of a config role or channel: its pinned "id", else the one an earlier setup.mjs apply saved. */
export function configId(config, key, savedIds = {}) {
	for (const role of config.roles ?? []) if (role.key === key) return role.id ?? savedIds[key] ?? null;
	for (const category of config.categories ?? []) for (const channel of category.channels ?? []) if (channel.key === key) return channel.id ?? savedIds[key] ?? null;
	return null;
}

/**
 * Publishes a message of an announcement channel to the servers that follow it. The bot needs Manage Messages in that
 * channel, because the message is the webhook's and not its own. Errors carry the status and Discord's message only.
 */
export async function publishMessage(botToken, channelId, messageId, fetchImpl = fetch) {
	const response = await fetchImpl(`https://discord.com/api/v10/channels/${channelId}/messages/${messageId}/crosspost`, {
		method: 'POST',
		headers: { Authorization: `Bot ${botToken}` },
		signal: AbortSignal.timeout(10_000),
	});
	if (response.ok) return;
	let data = {};
	try {
		data = JSON.parse(await response.text()) ?? {};
	} catch {
		// Not JSON: the status is enough.
	}
	const error = new Error(data.message ?? `HTTP ${response.status}`);
	error.status = response.status;
	error.code = data.code;
	throw error;
}

/**
 * The ledger: `sent` (SHA → { version, message_id, at, text_sha256 }) and `pending`, the same without a message ID for
 * a note whose POST started and has no known result. Files from before `pending` and `text_sha256` load as they are.
 */
export function readLedger(path) {
	const ledger = existsSync(path) ? JSON.parse(readFileSync(path, 'utf8')) : {};
	return { ...ledger, sent: ledger.sent ?? {}, pending: ledger.pending ?? {} };
}

/** Throws when the ledger could not be saved (it is replaced through a temporary file next to it). */
export function checkLedgerWritable(path) {
	mkdirSync(dirname(path), { recursive: true });
	writeFileSync(`${path}.tmp`, '', { mode: 0o600 });
	rmSync(`${path}.tmp`);
}

export function textHash(notes) {
	return createHash('sha256').update(notes.trim()).digest('hex');
}

/** Why this note should not be posted (again), as { sent } or { problem }, or null when it is new. */
export function ledgerRefusal(ledger, sha, hash) {
	const same = (entries) => Object.values(entries).find((entry) => entry.text_sha256 === hash);
	if (ledger.sent[sha]) return { sent: ledger.sent[sha] };
	if (ledger.pending[sha] ?? same(ledger.pending)) return { problem: 'an earlier attempt has an unknown result: check #changelog; if the note is not there, run again with --resend' };
	const posted = same(ledger.sent);
	if (posted) return { problem: `the same text was already posted for ${posted.version} (${posted.at}): write new notes, or pass --resend` };
	return null;
}

export function recordPending(path, ledger, sha, entry) {
	ledger.pending[sha] = entry;
	writeJson(path, ledger, 0o600);
}

/** Settles a pending note: `entry` when it was posted, null when Discord refused it. */
export function settle(path, ledger, sha, entry) {
	// Only this attempt's record and one of the same text are settled by it.
	for (const [key, pending] of Object.entries(ledger.pending)) if (key === sha || (entry && pending.text_sha256 === entry.text_sha256)) delete ledger.pending[key];
	if (entry) ledger.sent[sha] = entry;
	writeJson(path, ledger, 0o600);
}

/**
 * POSTs the payload with ?wait=true and returns the message ID. A 429 is waited out once when Discord asks for 10 s
 * or less. Errors carry the status and Discord's message only (never the URL).
 */
export async function sendWebhook(url, payload, fetchImpl = fetch, sleep = (ms) => new Promise((r) => setTimeout(r, ms))) {
	for (let attempt = 0; attempt < 2; attempt++) {
		const response = await fetchImpl(`${url}?wait=true`, {
			method: 'POST',
			headers: { 'Content-Type': 'application/json' },
			body: JSON.stringify(payload),
			signal: AbortSignal.timeout(10_000),
		});
		const text = await response.text();
		let data = {};
		try {
			data = JSON.parse(text) ?? {};
		} catch {
			// Not JSON (a proxy page): the status is enough.
		}
		if (response.ok) return data.id;
		if (response.status === 429 && attempt === 0 && Number(data.retry_after) <= 10) {
			await sleep(Math.ceil(Number(data.retry_after) * 1000));
			continue;
		}
		const error = new Error(data.message ?? `HTTP ${response.status}`);
		error.status = response.status;
		error.code = data.code;
		error.rawError = data;
		throw error;
	}
	throw new Error('rate limited twice');
}
