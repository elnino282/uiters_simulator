// What differs between config.json and an item that already exists. Pure: each function returns a list of
// { aspect, text }, which the planner prints as PROPOSE lines and never applies. `aspect` is the name an "accepted" note
// in config uses (lib/config.mjs ACCEPTABLE).
import { DANGEROUS, P, bitsOf, has, namesOf } from './permissions.mjs';

const ACTION_TYPES = { 1: 'block the message', 2: 'alert a channel', 3: 'time the member out', 4: 'block the member' };
const FILTERS = [['keywords', 'keyword_filter', 'keyword(s)'], ['regex', 'regex_patterns', 'regex pattern(s)']];

export const norm = (value) => String(value ?? '').normalize('NFC').trim().toLowerCase();

const hex = (color) => (color ? `#${color.toString(16).padStart(6, '0')}` : 'none');

/** The DANGEROUS permissions a role holds. */
export function dangerousOf(role) {
	const bits = BigInt(role.permissions ?? '0');
	return DANGEROUS.filter((name) => (bits & P[name]) === P[name]);
}

/** Name, colour, hoist, forbidden permissions and the Links requirement of a role. */
export function roleDrift(role, live) {
	const out = [];
	const add = (aspect, text) => out.push({ aspect, text: `${text} (Server Settings → Roles → ${live.name})` });
	if (norm(live.name) !== norm(role.name)) add('name', `is named "${live.name}": rename it, or change config`);
	if (role.color) {
		const color = live.colors?.primary_color ?? live.color ?? 0;
		if (color !== parseInt(role.color.slice(1), 16)) add('color', `colour is ${hex(color)}, config has ${role.color}`);
	}
	if (role.hoist !== undefined && Boolean(live.hoist) !== role.hoist) add('hoist', `"Display role members separately" is ${live.hoist ? 'on' : 'off'}, config has it ${role.hoist ? 'on' : 'off'}`);
	// The management roles get their permissions by hand, so there only Administrator needs config's consent.
	const forbidden = dangerousOf(live).filter((name) => (role.group === 'management' ? name === 'ADMINISTRATOR' && !role.administrator : true));
	if (forbidden.length) add('permissions', `has ${forbidden.join(', ')}, which config does not allow it: remove`);
	// Discord puts the key there, with the value null, on a role that has a Links requirement.
	if (role.group === 'linked' && !('guild_connections' in (live.tags ?? {}))) add('links', `has no Links requirement, so nobody can earn it: add UITERS SIMULATOR with "${role.condition}" in its Links tab`);
	return out;
}

/**
 * How the live overwrites fall short of config's list. `bot` is { ids: the bot's user and role IDs }: an overwrite on
 * either counts for "@bot". Besides what config declares, it finds what config does not: a deny on @everyone, another
 * role or member that is allowed something config denies @everyone, and a DANGEROUS allow (not on the managed role of
 * another bot, which config cannot declare).
 * @param roleId  config role key → the live role's ID, or null while the role does not exist
 * @returns a list of texts
 */
export function overwriteDrift(list, raw, { guildId, everyonePerms, bot, roles, roleId }) {
	const out = [];
	const allowed = new Map(); // live ID → bits config allows it
	let denied = 0n;
	const nameOf = (id) => roles.find((role) => role.id === id)?.name ?? 'one member';
	for (const { target, allow, deny } of list ?? []) {
		const ids = target === '@everyone' ? [guildId] : target === '@bot' ? bot.ids : [roleId(target)];
		if (!ids[0]) continue;
		const live = raw.filter((overwrite) => ids.includes(overwrite.id));
		const sum = (field) => live.reduce((bits, overwrite) => bits | BigInt(overwrite[field] ?? '0'), 0n);
		const who = target.startsWith('@') ? (target === '@bot' ? 'the bot' : target) : nameOf(ids[0]);
		const missingDeny = bitsOf(deny) & ~sum('deny');
		const missingAllow = bitsOf(allow) & ~sum('allow');
		if (target === '@everyone') {
			denied = bitsOf(deny);
			const open = namesOf(missingDeny).filter((name) => has(BigInt(everyonePerms) | sum('allow'), name));
			if (open.length) out.push(`@everyone still has ${open.join(', ')}: deny`);
			const shut = namesOf(missingDeny).filter((name) => !open.includes(name));
			if (shut.length) out.push(`deny @everyone ${shut.join(', ')}`);
		} else if (missingDeny) out.push(`deny ${who} ${namesOf(missingDeny).join(', ')}`);
		if (missingAllow) out.push(`allow ${who} ${namesOf(missingAllow).join(', ')}`);
		for (const id of ids) allowed.set(id, bitsOf(allow));
	}
	for (const overwrite of raw) {
		if (bot.ids.includes(overwrite.id)) continue;
		const everyone = overwrite.id === guildId;
		const who = everyone ? '@everyone' : nameOf(overwrite.id);
		const undeclared = BigInt(overwrite.allow ?? '0') & ~(allowed.get(overwrite.id) ?? 0n);
		const extra = everyone ? 0n : undeclared & denied; // for @everyone itself: "still has", above
		if (extra) out.push(`${who} is allowed ${namesOf(extra).join(', ')}, which config denies @everyone: remove`);
		const managed = roles.find((role) => role.id === overwrite.id)?.managed;
		const dangerous = managed ? 0n : undeclared & bitsOf(DANGEROUS) & ~denied;
		if (dangerous) out.push(`${who} is allowed ${namesOf(dangerous).join(', ')}, which config does not declare: remove`);
		const shut = everyone ? namesOf(BigInt(overwrite.deny ?? '0') & ~denied) : [];
		if (shut.length) out.push(`@everyone is denied ${shut.join(', ')}, which config does not declare: remove the deny, or add it to config`);
	}
	return out;
}

/** State, actions, alert channel, limits and missing filter entries of an AutoMod rule. */
export function automodDrift(rule, live, { alertId, alertName }) {
	const out = [];
	const add = (aspect, text) => out.push({ aspect, text: `${text} (Server Settings → AutoMod → ${live.name})` });
	if (!live.enabled) add('enabled', 'is switched off: switch it on');
	const actions = live.actions ?? [];
	const blocks = actions.some((action) => action.type === 1);
	if (blocks !== (rule.block !== false)) add('block', blocks ? 'blocks the message, config only alerts' : 'does not block the message');
	const alerts = actions.filter((action) => action.type === 2).map((action) => action.metadata?.channel_id);
	if (alertId && !alerts.includes(alertId)) add('alert', `sends no alert to #${alertName}`);
	const others = actions.filter((action) => action.type > 2);
	if (others.length) add('actions', `also has the action(s) ${others.map((action) => ACTION_TYPES[action.type] ?? `type ${action.type}`).join(', ')}`);
	const metadata = live.trigger_metadata ?? {};
	if (rule.trigger === 'mention_spam') {
		if (metadata.mention_total_limit !== rule.mention_total_limit) add('mention_limit', `allows ${metadata.mention_total_limit ?? 'any number of'} mentions, config has ${rule.mention_total_limit}`);
		if (Boolean(metadata.mention_raid_protection_enabled) !== Boolean(rule.mention_raid_protection)) add('raid_protection', `mention raid protection is ${metadata.mention_raid_protection_enabled ? 'on' : 'off'}, config has it ${rule.mention_raid_protection ? 'on' : 'off'}`);
	}
	if (rule.trigger === 'keyword') {
		for (const [field, liveField, what] of FILTERS) {
			const missing = (rule[field] ?? []).filter((entry) => !(metadata[liveField] ?? []).includes(entry));
			if (missing.length) add('filter', `lacks ${missing.length} ${what} of config`);
		}
	}
	return out;
}

/**
 * Questions, answers, their roles and channels, and the default channels. `refs` maps config keys to what the planner
 * found; a blocked item (a CONFLICT of its own) is not compared again.
 */
export function onboardingDrift(wanted, live, refs, { roleName, channelName, configName }) {
	const out = [];
	const add = (aspect, text) => out.push({ aspect, text: `${text} (Server Settings → Onboarding)` });
	const isUsable = (key) => refs.get(key) && refs.get(key).status !== 'blocked';
	const compare = (keys, liveIds, nameOf) => {
		const usable = (keys ?? []).filter(isUsable);
		const ids = new Set((keys ?? []).map((key) => refs.get(key)?.id)); // blocked items too: config does list them
		return {
			missing: usable.filter((key) => !(liveIds ?? []).includes(refs.get(key).id)).map(configName),
			extra: (liveIds ?? []).filter((id) => !ids.has(id)).map(nameOf),
		};
	};
	const byTitle = (list, title) => (list ?? []).find((item) => norm(item.title) === norm(title));
	if ((live.mode ?? 0) !== wanted.mode) add('mode', `mode is ${live.mode}, config has ${wanted.mode}`);
	for (const prompt of wanted.prompts ?? []) {
		const livePrompt = byTitle(live.prompts, prompt.title);
		if (!livePrompt) {
			add('questions', `the question "${prompt.title}" is missing`);
			continue;
		}
		for (const option of prompt.options) {
			const label = `"${prompt.title}" → "${option.title}"`;
			const liveOption = byTitle(livePrompt.options, option.title);
			if (!liveOption) {
				if ([...(option.roles ?? []), ...(option.channels ?? [])].every(isUsable)) add('questions', `the answer ${label} is missing`);
				continue;
			}
			for (const [what, result] of [['role', compare(option.roles, liveOption.role_ids, roleName)], ['channel', compare(option.channels, liveOption.channel_ids, channelName)]]) {
				if (result.missing.length) add('questions', `the answer ${label} does not give the ${what} ${result.missing.join(', ')}`);
				if (result.extra.length) add('questions', `the answer ${label} gives the ${what} ${result.extra.join(', ')}, which config does not`);
			}
		}
		for (const option of livePrompt.options ?? []) if (!byTitle(prompt.options, option.title)) add('questions', `the answer "${prompt.title}" → "${option.title}" is not in config`);
	}
	for (const prompt of live.prompts ?? []) if (!byTitle(wanted.prompts, prompt.title)) add('questions', `the question "${prompt.title}" is not in config`);
	const defaults = compare(wanted.default_channels, live.default_channel_ids, channelName);
	if (defaults.missing.length) add('default_channels', `not among the default channels: ${defaults.missing.join(', ')}`);
	if (defaults.extra.length) add('extra_default_channels', `default channels that config does not list: ${defaults.extra.join(', ')}`);
	return out;
}
