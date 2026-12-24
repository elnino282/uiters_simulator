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
