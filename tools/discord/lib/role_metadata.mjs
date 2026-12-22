// Huy hiệu Discord (PD-107): the five values a member's UITERS role connection carries, as Discord's app role-connection
// metadata. The game server writes them per player (game/scripts/net/discord_rules.gd ROLE_*: keys must match); admins
// set each role's requirements on them in Server Settings → Roles → Links.
// Types: https://discord.com/developers/docs/resources/application-role-connection-metadata

export const METADATA_TYPE = Object.freeze({
	INTEGER_LESS_THAN_OR_EQUAL: 1,
	INTEGER_GREATER_THAN_OR_EQUAL: 2,
	INTEGER_EQUAL: 3,
	INTEGER_NOT_EQUAL: 4,
	DATETIME_LESS_THAN_OR_EQUAL: 5,
	DATETIME_GREATER_THAN_OR_EQUAL: 6,
	BOOLEAN_EQUAL: 7,
	BOOLEAN_NOT_EQUAL: 8,
});

// `year` is compared with "equal": the roles are the exact years, and "at least" would give a year-4 player all four.
export const ROLE_METADATA = Object.freeze([
	{ key: 'year', name: 'School year', description: 'UITERS school year (1-4), exactly', type: METADATA_TYPE.INTEGER_EQUAL,
		name_localizations: { vi: 'Năm học' }, description_localizations: { vi: 'Đúng năm học trong UITERS (1-4)' } },
	{ key: 'graduated', name: 'Graduated', description: 'Graduated in UITERS (800 ĐRL)', type: METADATA_TYPE.BOOLEAN_EQUAL,
		name_localizations: { vi: 'Tốt nghiệp' }, description_localizations: { vi: 'Đã tốt nghiệp trong UITERS (800 ĐRL)' } },
	{ key: 'drl', name: 'ĐRL', description: 'Training points (ĐRL) at least', type: METADATA_TYPE.INTEGER_GREATER_THAN_OR_EQUAL,
		name_localizations: { vi: 'ĐRL' }, description_localizations: { vi: 'Điểm rèn luyện từ' } },
	{ key: 'best_elo', name: 'Best Elo', description: 'Highest minigame Elo at least', type: METADATA_TYPE.INTEGER_GREATER_THAN_OR_EQUAL,
		name_localizations: { vi: 'Elo cao nhất' }, description_localizations: { vi: 'Elo cao nhất ở một minigame từ' } },
	{ key: 'first_played', name: 'Playing since', description: 'Days since the UITERS account was made, at least', type: METADATA_TYPE.DATETIME_LESS_THAN_OR_EQUAL,
		name_localizations: { vi: 'Chơi từ' }, description_localizations: { vi: 'Số ngày từ khi tạo tài khoản UITERS, từ' } },
]);

const KEY = /^[a-z0-9_]{1,50}$/;

/** Problems with a metadata list against Discord's limits (an empty list is fine). */
export function validateRoleMetadata(records) {
	const problems = [];
	if (!Array.isArray(records)) return ['metadata must be a list'];
	if (records.length > 5) problems.push(`at most 5 records, got ${records.length}`);
	const seen = new Set();
	for (const record of records) {
		if (!KEY.test(record.key ?? '')) problems.push(`key "${record.key}" must be 1-50 of a-z, 0-9, _`);
		if (seen.has(record.key)) problems.push(`key "${record.key}" repeats`);
		seen.add(record.key);
		if (!Object.values(METADATA_TYPE).includes(record.type)) problems.push(`${record.key}: unknown type ${record.type}`);
		for (const [field, max] of [['name', 100], ['description', 200]]) {
			const texts = [record[field], ...Object.values(record[`${field}_localizations`] ?? {})];
			if (texts.some((text) => typeof text !== 'string' || text.length < 1 || text.length > max)) {
				problems.push(`${record.key}: ${field} must be 1-${max} characters`);
			}
		}
	}
	return problems;
}

/** Whether the live list already equals ours (key, type, names and descriptions). */
export function sameMetadata(live, wanted) {
	const norm = (list) => JSON.stringify((list ?? []).map((r) => ({
		key: r.key, type: r.type, name: r.name, description: r.description,
		name_localizations: r.name_localizations ?? {}, description_localizations: r.description_localizations ?? {},
	})).sort((a, b) => a.key.localeCompare(b.key)));
	return norm(live) === norm(wanted);
}
