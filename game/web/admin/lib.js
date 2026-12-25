// What the admin page works out without a page (PD-125): searching, comparing and wording. No DOM, no request, so that
// tests/web_admin.mjs can run it in Node.

/** `text` without case and diacritics. */
export const plain = (text) => String(text).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replaceAll('đ', 'd');

/** Whether `text` holds every word of `wanted`, in any order. */
export const holdsWords = (text, wanted) => {
	const where = plain(text);
	return plain(wanted).split(/\s+/).every((word) => where.includes(word));
};

/** One line, as the server stores what was typed. */
export const oneLine = (text) => String(text).replace(/\s/g, ' ').trim();

export function ago(seconds, now) {
	const minutes = Math.max(0, Math.floor((now - seconds) / 60));
	if (minutes < 60) return `${minutes} phút`;
	return minutes < 48 * 60 ? `${Math.floor(minutes / 60)} giờ` : `${Math.floor(minutes / 1440)} ngày`;
}

export function changesText(changes) {
	const parts = [[changes.added, 'câu mới'], [changes.changed, 'câu sửa'], [changes.hidden, 'câu ẩn'], [changes.shown, 'câu hiện lại'], [changes.removed, 'câu không còn trong bộ']]
		.filter(([count]) => count > 0).map(([count, text]) => `${count} ${text}`);
	return parts.length ? parts.join(', ') : 'không khác bộ đang dùng';
}

// --- reports ---

/** Open reports as one entry per reported player, in the order of their first report: [{target, rows}]. */
export function groupReports(rows) {
	const groups = new Map();
	for (const row of rows) {
		if (!groups.has(row.target)) groups.set(row.target, { target: row.target, rows: [] });
		groups.get(row.target).rows.push(row);
	}
	return [...groups.values()];
}

/** The reasons of `rows`, each once, as the first words of a ban's reason. */
export const reasonsOf = (rows) => [...new Set(rows.map((row) => row.reason))].join(', ');

/** The reasons a locked player may read (AccountLock.REASONS has the same codes): code → words. */
export const LOCK_REASONS = {
	harassment: 'Quấy rối người chơi khác',
	offensive: 'Ngôn từ thô tục, xúc phạm',
	spam: 'Spam tin nhắn',
	cheating: 'Gian lận điểm hoặc trận đấu',
};

const REPORT_CODES = { 'Quấy rối': 'harassment', 'Thô tục': 'offensive', Spam: 'spam' };

/** The code a ban starts with: the open reports' reason when they all give the same one, else the one of the ban being
 * changed (`last`: its audit row), else none. */
export function lockReason(reports, last) {
	const codes = [...new Set(reports.map((row) => REPORT_CODES[row.reason] || ''))];
	if (codes.length) return codes.length === 1 ? codes[0] : '';
	return Object.hasOwn(LOCK_REASONS, last?.detail?.why ?? '') ? last.detail.why : '';
}

// --- questions ---

/** `filter`: {text, subject, category, level, state: '' | 'draft' | 'shown' | 'hidden'}; `changed`: the IDs that differ
 * from the bank in use. */
export function filterQuestions(rows, filter, changed) {
	return rows.filter((row) => (!filter.subject || row.subject === filter.subject)
		&& (!filter.category || row.category === filter.category)
		&& (!filter.level || row.difficulty === Number(filter.level))
		&& (!filter.state || (filter.state === 'draft' ? changed.has(row.id) : (filter.state === 'hidden') === Boolean(row.hidden)))
		&& (!filter.text.trim() || holdsWords([row.id, row.text, ...row.choices, row.why].join(' '), filter.text)));
}

/** Subject → the category most of its questions have. */
export function usualCategories(rows) {
	const counts = {};
	for (const row of rows) {
		counts[row.subject] ??= {};
		counts[row.subject][row.category] = (counts[row.subject][row.category] || 0) + 1;
	}
	return Object.fromEntries(Object.entries(counts).map(([subject, of]) => [subject, Object.entries(of).sort((a, b) => b[1] - a[1])[0][0]]));
}

/** What a question's fields were and are: [{name, before, after}], only those that differ. `names` words a category. */
export function questionChanges(before, after, names) {
	const letter = (row) => (row.answer >= 0 ? `${'ABCD'[row.answer]}. ${row.choices[row.answer]}` : '');
	const fields = (row) => [['Câu hỏi', row.text], ...row.choices.map((text, i) => [`Đáp án ${'ABCD'[i]}`, text]), ['Đáp án đúng', letter(row)],
		['Giải thích', row.why], ['Chủ đề', names[row.category] || row.category], ['Độ khó', String(row.difficulty)], ['Ghi chú', row.note || '']];
	const old = fields(before);
	return fields(after).map(([name, value], i) => ({ name, before: old[i][1], after: value })).filter((one) => one.before !== one.after);
}

// --- daily challenges ---

/** Whether the words of a challenge miss its target; the server's check says the same (AdminRules.challenge_warnings). */
export function missesTarget(row) {
	const counts = ['rounds', 'completed'].includes(row.metric);
	return (row.target > 1 || !counts) && !(String(row.text).match(/\d+/g) || []).map(Number).includes(row.target);
}

/** What changed in one challenge since it was loaded (`old` undefined: a new one), as words. */
export function challengeChanges(row, old) {
	if (!old) return ['thử thách mới'];
	const value = (number) => (Number.isFinite(number) ? number : 'trống');
	return [
		row.enabled !== old.enabled ? (row.enabled ? 'bật' : 'tắt') : '',
		oneLine(row.text) !== oneLine(old.text) ? `câu chữ thành "${oneLine(row.text)}"` : '',
		row.target !== old.target ? `mục tiêu ${old.target} → ${value(row.target)}` : '',
		row.reward !== old.reward ? `thưởng ${old.reward} → ${value(row.reward)}` : '',
	].filter(Boolean);
}

/** Whether two lists of challenges are the same but for the IDs of new ones. */
export function sameChallenges(a, b) {
	const key = (row) => JSON.stringify([oneLine(row.text), row.game, row.metric, row.target, Boolean(row.total), row.reward, row.enabled]);
	return a.length === b.length && a.every((row, i) => key(row) === key(b[i]));
}

// --- numbers (PD-128): days are Vietnam day numbers, and docs/ANALYTICS.md defines each number ---

/** No rate and no median of fewer people than this: one of them could be recognised in it, and it says little. */
export const FEW = 20;
export const MOST_DAYS = 90;
/** Who was online on a day is kept this long (ServerActivity.KEEP_DAYS). */
export const KEPT_DAYS = 210;
const DAY_MS = 864e5;
export const dateOfDay = (day) => new Date(day * DAY_MS).toISOString().slice(0, 10);
/** "2026-12-25" → its day number, NaN when it is no date. */
export const dayOfDate = (text) => (/^\d{4}-\d\d-\d\d$/.test(text) ? Date.parse(`${text}T00:00:00Z`) / DAY_MS : NaN);

/** The days an address asks for: "28" is the 28 days up to yesterday, "2026-12-01_2026-12-25" those days. Null when it
 * makes no sense, or covers more than the server answers. */
export function rangeOf(text, today) {
	if (/^\d{1,2}$/.test(text)) {
		const days = Number(text);
		return days >= 1 && days <= MOST_DAYS ? { first: today - days, last: today - 1, days, text } : null;
	}
	const [first, last] = text.split('_').map(dayOfDate);
	if (!(first >= 1 && last >= first && last <= today && last - first < MOST_DAYS)) return null;
	return { first, last, days: last - first + 1, text };
}

/** One value for each day of `first` to `last`; a day without a row is 0. Null when the server had no answer. */
export function byDay(rows, first, last, key = 'count') {
	if (!rows) return null;
	const values = new Map(rows.map((row) => [row.day, row[key]]));
	return Array.from({ length: last - first + 1 }, (_, i) => values.get(first + i) || 0);
}

export const sum = (values) => values.reduce((all, one) => all + one, 0);
export const mean = (values) => (values.length ? sum(values) / values.length : null);
/** `part` of `whole` as a share, null when there are too few to say one. */
export const rate = (part, whole, least = FEW) => (whole >= least ? part / whole : null);

function median(values) {
	const sorted = [...values].sort((a, b) => a - b);
	const half = sorted.length >> 1;
	return sorted.length % 2 ? sorted[half] : (sorted[half - 1] + sorted[half]) / 2;
}

/** How `now` differs from `before`: {way: 1 | 0 | -1, share: null when there was too little before to say one}. */
export function change(now, before, least = FEW) {
	if (now === null || before === null) return null;
	return { way: Math.sign(now - before), share: before >= least ? (now - before) / before : null, by: now - before };
}

/** The days far from what was usual: [{at: index, value, low, high}]. Usual is the median of the 28 values before,
 * give or take three times their spread (the median distance from it), once there are 14 of them. */
export function oddDays(values, from = 0) {
	const out = [];
	for (let i = Math.max(from, 14); i < values.length; i++) {
		const before = values.slice(Math.max(0, i - 28), i).filter((one) => one !== null);
		if (before.length < 14 || values[i] === null) continue;
		const usual = median(before);
		const spread = Math.max(5, 3 * 1.4826 * median(before.map((one) => Math.abs(one - usual))));
		if (Math.abs(values[i] - usual) > spread) out.push({ at: i, value: values[i], low: Math.max(0, Math.round(usual - spread)), high: Math.round(usual + spread) });
	}
	return out;
}

/** Of the accounts created on the days `first` to `last`, how many were back exactly `after` days later: {kept, of}. `of`
 * leaves out those whose day is not over yet. */
export function keptAfter(born, kept, first, last, after, today) {
	const until = Math.min(last, today - 1 - after);
	const within = (day) => day >= first && day <= until;
	return { kept: sum(kept.filter((row) => row.after === after && within(row.born)).map((row) => row.count)),
		of: sum(born.filter((row) => row.day !== null && within(row.day)).map((row) => row.count)) };
}

/** The accounts in groups by when they were created: each day up to 14 days, else each week from Monday.
 * [{first, last, size, cells: [{after, kept, of}]}] without the groups nobody belongs to. */
export function cohorts(born, kept, first, last, afters, today) {
	const out = [];
	for (let day = first; day <= last;) {
		const end = last - first < 14 ? day : Math.min(last, day + 6 - ((day + 3) % 7));
		const size = keptAfter(born, [], day, end, -1, today + MOST_DAYS).of;
		if (size) out.push({ first: day, last: end, size, cells: afters.map((after) => ({ after, ...keptAfter(born, kept, day, end, after, today) })) });
		day = end + 1;
	}
	return out;
}

/** Round numbers from 0 to at least `most`, five at the most. */
export function ticks(most) {
	const rough = Math.max(most, 1e-9) / 4;
	const power = 10 ** Math.floor(Math.log10(rough));
	const step = [1, 2, 2.5, 5, 10].map((one) => one * power).find((one) => one >= rough * 0.999 && (most < 4 || Number.isInteger(one))) || 10 * power;
	const whole = most >= 1 && step < 1 ? 1 : step;
	return Array.from({ length: Math.ceil(most / whole - 1e-9) + 1 }, (_, i) => Number((i * whole).toPrecision(12)));
}

/** A table as CSV that Excel opens with its Vietnamese letters. A text that a spreadsheet would run gets a quote before it. */
export function csv(names, rows) {
	const cell = (value) => {
		if (value === null || value === undefined) return '';
		if (typeof value === 'number') return String(value);
		const text = /^[=+\-@\t\r]/.test(value) ? `'${value}` : String(value);
		return /[",\n\r]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text;
	};
	return `\ufeff${[names, ...rows].map((row) => row.map(cell).join(',')).join('\r\n')}\r\n`;
}
