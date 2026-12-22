// Discord permission bits (https://discord.com/developers/docs/topics/permissions) and the checks the planner needs.

export const P = Object.freeze({
	CREATE_INSTANT_INVITE: 1n << 0n,
	KICK_MEMBERS: 1n << 1n,
	BAN_MEMBERS: 1n << 2n,
	ADMINISTRATOR: 1n << 3n,
	MANAGE_CHANNELS: 1n << 4n,
	MANAGE_GUILD: 1n << 5n,
	ADD_REACTIONS: 1n << 6n,
	VIEW_AUDIT_LOG: 1n << 7n,
	PRIORITY_SPEAKER: 1n << 8n,
	STREAM: 1n << 9n,
	VIEW_CHANNEL: 1n << 10n,
	SEND_MESSAGES: 1n << 11n,
	SEND_TTS_MESSAGES: 1n << 12n,
	MANAGE_MESSAGES: 1n << 13n,
	EMBED_LINKS: 1n << 14n,
	ATTACH_FILES: 1n << 15n,
	READ_MESSAGE_HISTORY: 1n << 16n,
	MENTION_EVERYONE: 1n << 17n,
	USE_EXTERNAL_EMOJIS: 1n << 18n,
	VIEW_GUILD_INSIGHTS: 1n << 19n,
	CONNECT: 1n << 20n,
	SPEAK: 1n << 21n,
	MUTE_MEMBERS: 1n << 22n,
	DEAFEN_MEMBERS: 1n << 23n,
	MOVE_MEMBERS: 1n << 24n,
	USE_VAD: 1n << 25n,
	CHANGE_NICKNAME: 1n << 26n,
	MANAGE_NICKNAMES: 1n << 27n,
	MANAGE_ROLES: 1n << 28n,
	MANAGE_WEBHOOKS: 1n << 29n,
	MANAGE_GUILD_EXPRESSIONS: 1n << 30n,
	USE_APPLICATION_COMMANDS: 1n << 31n,
	REQUEST_TO_SPEAK: 1n << 32n,
	MANAGE_EVENTS: 1n << 33n,
	MANAGE_THREADS: 1n << 34n,
	CREATE_PUBLIC_THREADS: 1n << 35n,
	CREATE_PRIVATE_THREADS: 1n << 36n,
	USE_EXTERNAL_STICKERS: 1n << 37n,
	SEND_MESSAGES_IN_THREADS: 1n << 38n,
	USE_EMBEDDED_ACTIVITIES: 1n << 39n,
	MODERATE_MEMBERS: 1n << 40n,
	VIEW_CREATOR_MONETIZATION_ANALYTICS: 1n << 41n,
	USE_SOUNDBOARD: 1n << 42n,
	CREATE_GUILD_EXPRESSIONS: 1n << 43n,
	CREATE_EVENTS: 1n << 44n,
	USE_EXTERNAL_SOUNDS: 1n << 45n,
	SEND_VOICE_MESSAGES: 1n << 46n,
	SEND_POLLS: 1n << 49n,
	USE_EXTERNAL_APPS: 1n << 50n,
	PIN_MESSAGES: 1n << 51n,
});

/** Bits that must never be on a role members can pick for themselves (and that this tool never grants). */
export const DANGEROUS = [
	'ADMINISTRATOR', 'KICK_MEMBERS', 'BAN_MEMBERS', 'MANAGE_CHANNELS', 'MANAGE_GUILD', 'VIEW_AUDIT_LOG',
	'MANAGE_MESSAGES', 'MENTION_EVERYONE', 'MUTE_MEMBERS', 'DEAFEN_MEMBERS', 'MOVE_MEMBERS', 'MANAGE_NICKNAMES',
	'MANAGE_ROLES', 'MANAGE_WEBHOOKS', 'MANAGE_GUILD_EXPRESSIONS', 'MANAGE_EVENTS', 'MANAGE_THREADS',
	'MODERATE_MEMBERS', 'VIEW_GUILD_INSIGHTS', 'VIEW_CREATOR_MONETIZATION_ANALYTICS', 'CREATE_GUILD_EXPRESSIONS',
	'CREATE_EVENTS', 'PIN_MESSAGES',
];

/** What the bot needs for each part of the run. */
export const NEEDED = Object.freeze({
	read: ['VIEW_CHANNEL'],
	roles: ['MANAGE_ROLES'],
	channels: ['MANAGE_CHANNELS', 'VIEW_CHANNEL'],
	messages: ['VIEW_CHANNEL', 'SEND_MESSAGES', 'EMBED_LINKS'],
	onboarding: ['MANAGE_GUILD', 'MANAGE_ROLES'],
	automod: ['MANAGE_GUILD'],
	webhook: ['MANAGE_WEBHOOKS'],
	events: ['CREATE_EVENTS'],
	branding: ['CHANGE_NICKNAME'],
});

/** The invite permission integer: every bit in NEEDED, and nothing else (no Administrator). */
export function invitePermissions() {
	let bits = 0n;
	for (const names of Object.values(NEEDED)) for (const name of names) bits |= P[name];
	return bits;
}

export function bitsOf(names = []) {
	let bits = 0n;
	for (const name of names) {
		if (!(name in P)) throw new Error(`unknown permission ${name}`);
		bits |= P[name];
	}
	return bits;
}

export function namesOf(bits) {
	return Object.entries(P).filter(([, bit]) => (bits & bit) === bit).map(([name]) => name);
}

/** True when the bits include the permission, or Administrator (which implies every permission). */
export function has(bits, name) {
	if (!(name in P)) throw new Error(`unknown permission ${name}`);
	return (bits & P[name]) === P[name] || (bits & P.ADMINISTRATOR) === P.ADMINISTRATOR;
}

/** The member's guild-level permissions: @everyone plus each of its roles; Administrator implies all. */
export function guildPermissions(guildId, roles, memberRoleIds, isOwner = false) {
	if (isOwner) return P.ADMINISTRATOR;
	const byId = new Map(roles.map((role) => [role.id, role]));
	let bits = BigInt(byId.get(guildId)?.permissions ?? '0');
	for (const id of memberRoleIds) bits |= BigInt(byId.get(id)?.permissions ?? '0');
	return bits;
}

/** A member's permissions in a channel or category: Discord's order is @everyone, then its roles, then the member. */
export function permissionsIn(base, overwrites, guildId, memberRoleIds, userId) {
	const sum = (list, field) => list.reduce((bits, overwrite) => bits | BigInt(overwrite[field] ?? '0'), 0n);
	return [[guildId], memberRoleIds, [userId]].reduce((bits, ids) => {
		const own = overwrites.filter((overwrite) => ids.includes(overwrite.id));
		return (bits & ~sum(own, 'deny')) | sum(own, 'allow');
	}, base);
}

/** Highest role position among the member's roles (0 = only @everyone). */
export function highestPosition(roles, memberRoleIds) {
	let top = 0;
	for (const role of roles) if (memberRoleIds.includes(role.id)) top = Math.max(top, role.position);
	return top;
}

/**
 * Whether @everyone can view and send in a channel, from the @everyone role and the channel's own overwrites
 * (Discord's rule: base, then the @everyone overwrite). Used for the onboarding default-channel requirement and to
 * check that a "private" channel really is private.
 */
export function everyoneCan(guildId, everyonePermissions, overwrites = [], names = ['VIEW_CHANNEL']) {
	let bits = BigInt(everyonePermissions ?? '0');
	if ((bits & P.ADMINISTRATOR) === P.ADMINISTRATOR) return true;
	const own = overwrites.find((overwrite) => overwrite.id === guildId);
	if (own) {
		bits &= ~BigInt(own.deny ?? '0');
		bits |= BigInt(own.allow ?? '0');
	}
	return names.every((name) => (bits & P[name]) === P[name]);
}
