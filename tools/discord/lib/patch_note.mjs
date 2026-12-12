// Patch notes: merged pull requests between two releases → one Đậu Đậu embed. Pure functions plus the ledger that
// keeps one note per commit SHA.
import { existsSync, readFileSync } from 'node:fs';
import { writeJson } from './apply.mjs';

export const FIELD = '\x1f';
export const RECORD = '\x1e';
export const GIT_FORMAT = '%H%x1f%s%x1f%b%x1e';
const EMBED_DESCRIPTION = 4096;
const EMBED_TOTAL = 6000;

/**
 * Pull requests from `git log --first-parent --format=GIT_FORMAT`: merge commits ("Merge pull request #N from …",
 * title on the first body line) and squash merges ("Title (#N)"). Other commits are not announced.
 */
export function parseChanges(log) {
	const changes = [];
	for (const record of log.split(RECORD)) {
		const [sha, subject, body] = record.replace(/^\s+/, '').split(FIELD);
		if (!sha || !subject) continue;
		const merge = subject.match(/^Merge pull request #(\d+) from /);
		if (merge) {
			const title = (body ?? '').split('\n').map((line) => line.trim()).find(Boolean) ?? subject;
			changes.push({ number: Number(merge[1]), title, sha });
			continue;
		}
		const squash = subject.match(/^(.*\S)\s+\(#(\d+)\)$/);
		if (squash) changes.push({ number: Number(squash[2]), title: squash[1], sha });
	}
	return changes;
}

function dateIn(timeZone, instant) {
	return new Intl.DateTimeFormat('vi-VN', { timeZone, day: '2-digit', month: '2-digit', year: 'numeric' }).format(new Date(instant));
}

/** The webhook payload. Pings nobody: allowed_mentions parse is empty. */
export function buildPayload({ version, sha, changes, notes, branding, now = Date.now(), timeZone = 'Asia/Ho_Chi_Minh' }) {
	const intro = (notes ?? '').trim() || 'Đậu Đậu vừa mang bản mới lên server, vào chơi thử nha! 🌱';
	const head = `${intro}\n\n**Có gì mới**\n`;
	const lines = changes.map((change) => `• ${change.title} (#${change.number})`);
	let body = '';
	let shown = 0;
	for (const line of lines) {
		const rest = lines.length - shown - 1;
		const tail = rest > 0 ? `\n• … và ${rest} thay đổi khác` : '';
		if ((head + body + line + tail).length > EMBED_DESCRIPTION - 8) break;
		body += `${line}\n`;
		shown++;
	}
	if (shown < lines.length) body += `• … và ${lines.length - shown} thay đổi khác\n`;
	if (!lines.length) body = '• Sửa lỗi nhỏ và cải thiện trải nghiệm\n';
	const embed = {
		author: { name: branding.name },
		title: `Bản cập nhật ${dateIn(timeZone, now)}`,
		url: branding.site_url,
		description: (head + body).trimEnd(),
		color: parseInt(branding.color.slice(1), 16),
		footer: { text: `release ${version} · ${sha.slice(0, 7)}` },
		timestamp: new Date(now).toISOString(),
	};
	const total = embed.author.name.length + embed.title.length + embed.description.length + embed.footer.text.length;
	if (total > EMBED_TOTAL) throw new Error(`embed too long (${total} characters)`);
	return { username: branding.name, embeds: [embed], allowed_mentions: { parse: [] } };
}

export function readLedger(path) {
	if (!existsSync(path)) return { sent: {} };
	return { sent: {}, ...JSON.parse(readFileSync(path, 'utf8')) };
}

export function recordSent(path, ledger, sha, entry) {
	ledger.sent[sha] = entry;
	writeJson(path, ledger, 0o600);
}

/** The most recently sent SHA in the ledger, or null. */
export function lastSent(ledger) {
	const entries = Object.entries(ledger.sent ?? {});
	if (!entries.length) return null;
	entries.sort((a, b) => String(a[1].at).localeCompare(String(b[1].at)));
	return entries.at(-1)[0];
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
			data = JSON.parse(text);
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
		throw error;
	}
	throw new Error('rate limited twice');
}
