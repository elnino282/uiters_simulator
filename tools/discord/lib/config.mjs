// Checks config.json before any network call. Limits come from the Discord docs (checked 2026-12-11); where Discord
// documents none (onboarding text lengths) the caps are the conservative ones of the Discord app.
import { mentionedKeys } from './messages.mjs';
import { DANGEROUS, P } from './permissions.mjs';

export const TYPES = Object.freeze({ text: 0, voice: 2, category: 4, announcement: 5, forum: 15 });
export const WEEKDAYS = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
const KEY = /^[a-z][a-z0-9_]*$/;
const COLOR = /^#[0-9a-f]{6}$/i;
const TEXT_NAME = /^[^\sA-Z#]{1,100}$/u;
const TRIGGERS = ['keyword', 'spam', 'keyword_preset', 'mention_spam'];
const PRESETS = ['profanity', 'sexual_content', 'slurs'];
export const LIMITS = Object.freeze({
	channels: 500,
	perCategory: 50,
	roles: 250,
	forumTags: 20,
	forumTagName: 20,
	topic: 1024,
	keywords: 1000,
	keywordLength: 60,
	regex: 10,
	regexLength: 260,
	allowList: 100,
	blockMessage: 150,
	exemptRoles: 20,
	exemptChannels: 50,
	mentionTotal: 50,
	promptTitle: 100,
	optionTitle: 50,
	optionDescription: 100,
	promptOptions: 25,
	prompts: 15,
	eventName: 100,
	eventDescription: 1000,
	embedTitle: 256,
	embedDescription: 4096,
	nick: 32,
	webhookName: 80,
});
// Discord's per-guild cap on each AutoMod trigger type.
export const AUTOMOD_CAPS = Object.freeze({ keyword: 6, spam: 1, keyword_preset: 1, mention_spam: 1 });
// The differences from the server an item's "accepted" note ({ "<aspect>": "why" }) may cover. Permissions are not among
// them: a wanted permission is written in config itself (overwrites, "administrator").
export const ACCEPTABLE = Object.freeze({
	role: ['name', 'color', 'hoist', 'links', 'no_permissions'],
	category: ['name'],
	channel: ['name', 'type', 'topic', 'tags'],
	automod: ['enabled', 'block', 'alert', 'actions', 'mention_limit', 'raid_protection', 'filter'],
	onboarding: ['mode', 'questions', 'default_channels', 'extra_default_channels'],
});

/** Returns a list of problems (empty when the config is usable). */
export function validateConfig(config) {
	const errors = [];
	const keys = new Map();
	const claim = (key, kind, where) => {
		if (typeof key !== 'string' || !KEY.test(key)) errors.push(`${where}: key "${key}" must be snake_case`);
		else if (keys.has(key)) errors.push(`${where}: key "${key}" is used twice`);
		else keys.set(key, kind);
	};
	const permissionList = (list, where) => {
		for (const name of list ?? []) if (!(name in P)) errors.push(`${where}: unknown permission ${name}`);
	};
	const accepted = (item, kind, where) => {
		for (const [aspect, reason] of Object.entries(item.accepted ?? {})) {
			if (!ACCEPTABLE[kind].includes(aspect)) errors.push(`${where}: "accepted" cannot cover "${aspect}" (${ACCEPTABLE[kind].join(', ')})`);
			if (typeof reason !== 'string' || !reason.trim()) errors.push(`${where}: "accepted" ${aspect} needs a reason`);
		}
	};

	const branding = config.branding ?? {};
	if (!branding.name || branding.name.length > LIMITS.nick) errors.push(`branding.name must be 1–${LIMITS.nick} characters`);
	if (/discord|clyde/i.test(branding.name ?? '')) errors.push('branding.name may not contain "discord" or "clyde"');
	if (!COLOR.test(branding.color ?? '')) errors.push('branding.color must be #rrggbb');
	if (!Number.isInteger(branding.avatar_scale) || branding.avatar_scale < 1) errors.push('branding.avatar_scale must be a whole number ≥ 1');

	const roleNames = new Set();
	for (const role of config.roles ?? []) {
		claim(role.key, 'role', `role ${role.name}`);
		if (!role.name || role.name.length > 100) errors.push(`role ${role.key}: name must be 1–100 characters`);
		const folded = (role.name ?? '').normalize('NFC').toLowerCase();
		if (roleNames.has(folded)) errors.push(`role ${role.key}: name "${role.name}" is used twice`);
		roleNames.add(folded);
		if (role.color !== undefined && !COLOR.test(role.color)) errors.push(`role ${role.key}: color must be #rrggbb`);
		accepted(role, 'role', `role ${role.key}`);
		if (role.group === 'linked' && !role.condition) errors.push(`role ${role.key}: a linked role needs its "condition" (what an admin sets in the role's Links tab)`);
		if (role.administrator !== undefined && (typeof role.administrator !== 'boolean' || role.group !== 'management')) errors.push(`role ${role.key}: "administrator" is true or false, on a management role`);
		if (role.permissions !== undefined && role.permissions !== '0') {
			const bits = BigInt(role.permissions);
			const dangerous = DANGEROUS.filter((name) => (bits & P[name]) === P[name]);
			errors.push(`role ${role.key}: this tool creates roles without permissions (found ${dangerous.length ? dangerous.join(', ') : role.permissions}); give management permissions by hand`);
		}
	}

	const overwrites = (list, where) => {
		for (const overwrite of list ?? []) {
			const target = overwrite.target;
			if (target !== '@everyone' && target !== '@bot' && keys.get(target) !== 'role') errors.push(`${where}: overwrite target ${target} is not @everyone, @bot or a role key`);
			permissionList(overwrite.allow, where);
			permissionList(overwrite.deny, where);
		}
	};
	const isPrivate = (list) => (list ?? []).some((o) => o.target === '@everyone' && (o.deny ?? []).includes('VIEW_CHANNEL'));

	for (const category of config.categories ?? []) {
		claim(category.key, 'category', `category ${category.name}`);
		if (!category.name || category.name.length > 100) errors.push(`category ${category.key}: name must be 1–100 characters`);
		overwrites(category.overwrites, `category ${category.key}`);
		accepted(category, 'category', `category ${category.key}`);
		if (category.private && !isPrivate(category.overwrites)) errors.push(`category ${category.key}: private but @everyone is not denied VIEW_CHANNEL`);
		if ((category.channels ?? []).length > LIMITS.perCategory) errors.push(`category ${category.key}: more than ${LIMITS.perCategory} channels`);
		for (const channel of category.channels ?? []) {
			claim(channel.key, 'channel', `channel ${channel.name}`);
			if (!(channel.type in TYPES) || channel.type === 'category') errors.push(`channel ${channel.key}: type must be text, announcement, forum or voice`);
			if (channel.type !== 'voice' && !TEXT_NAME.test(channel.name ?? '')) errors.push(`channel ${channel.key}: "${channel.name}" must be lowercase, without spaces or #`);
			if (channel.type === 'voice' && (!channel.name || channel.name.length > 100)) errors.push(`channel ${channel.key}: name must be 1–100 characters`);
			if ((channel.topic ?? '').length > LIMITS.topic) errors.push(`channel ${channel.key}: topic over ${LIMITS.topic} characters`);
			overwrites(channel.overwrites, `channel ${channel.key}`);
			accepted(channel, 'channel', `channel ${channel.key}`);
			const effective = channel.overwrites ?? category.overwrites;
			if (channel.private && !isPrivate(effective)) errors.push(`channel ${channel.key}: private but @everyone is not denied VIEW_CHANNEL`);
			if (channel.type === 'forum') {
				const tags = channel.tags ?? [];
				if (tags.length > LIMITS.forumTags) errors.push(`channel ${channel.key}: more than ${LIMITS.forumTags} forum tags`);
				if (new Set(tags).size !== tags.length) errors.push(`channel ${channel.key}: forum tags must be unique`);
				for (const tag of tags) if (!tag || tag.length > LIMITS.forumTagName) errors.push(`channel ${channel.key}: tag "${tag}" must be 1–${LIMITS.forumTagName} characters`);
			} else if (channel.tags) errors.push(`channel ${channel.key}: only forums have tags`);
			if (channel.seed && !config.messages?.[channel.seed]) errors.push(`channel ${channel.key}: seed message ${channel.seed} is missing`);
			if (channel.seed && !['text', 'announcement'].includes(channel.type)) errors.push(`channel ${channel.key}: seed messages need a text or announcement channel`);
		}
	}

	for (const [key, message] of Object.entries(config.messages ?? {})) {
		if (!message.title || message.title.length > LIMITS.embedTitle) errors.push(`message ${key}: title must be 1–${LIMITS.embedTitle} characters`);
		if (!message.description || message.description.length > LIMITS.embedDescription) errors.push(`message ${key}: description must be 1–${LIMITS.embedDescription} characters`);
		for (const mentioned of mentionedKeys(message.description)) if (keys.get(mentioned) !== 'channel') errors.push(`message ${key}: {#${mentioned}} is not a channel key`);
	}

	const channelKind = (key) => keys.get(key) === 'channel';
	const onboarding = config.onboarding;
	if (onboarding) {
		accepted(onboarding, 'onboarding', 'onboarding');
		if (![0, 1].includes(onboarding.mode)) errors.push('onboarding.mode must be 0 (default) or 1 (advanced)');
		for (const key of onboarding.default_channels ?? []) if (!channelKind(key)) errors.push(`onboarding: default channel ${key} is not a channel key`);
		if ((onboarding.prompts ?? []).length > LIMITS.prompts) errors.push(`onboarding: more than ${LIMITS.prompts} questions`);
		for (const prompt of onboarding.prompts ?? []) {
			claim(prompt.key, 'prompt', `onboarding question ${prompt.title}`);
			if (!prompt.title || prompt.title.length > LIMITS.promptTitle) errors.push(`onboarding ${prompt.key}: title must be 1–${LIMITS.promptTitle} characters`);
			if (!['dropdown', 'multiple_choice'].includes(prompt.type)) errors.push(`onboarding ${prompt.key}: type must be dropdown or multiple_choice`);
			const options = prompt.options ?? [];
			if (!options.length || options.length > LIMITS.promptOptions) errors.push(`onboarding ${prompt.key}: 1–${LIMITS.promptOptions} options`);
			for (const option of options) {
				claim(option.key, 'option', `onboarding option ${option.title}`);
				if (!option.title || option.title.length > LIMITS.optionTitle) errors.push(`onboarding ${option.key}: title must be 1–${LIMITS.optionTitle} characters`);
				if ((option.description ?? '').length > LIMITS.optionDescription) errors.push(`onboarding ${option.key}: description over ${LIMITS.optionDescription} characters`);
				if (!(option.roles ?? []).length && !(option.channels ?? []).length) errors.push(`onboarding ${option.key}: needs at least one role or channel`);
				for (const key of option.roles ?? []) if (keys.get(key) !== 'role') errors.push(`onboarding ${option.key}: ${key} is not a role key`);
				for (const key of option.channels ?? []) if (!channelKind(key)) errors.push(`onboarding ${option.key}: ${key} is not a channel key`);
			}
		}
	}

	const automodNames = new Set();
	for (const rule of config.automod ?? []) {
		claim(rule.key, 'automod', `automod ${rule.name}`);
		accepted(rule, 'automod', `automod ${rule.key}`);
		if (!rule.name || rule.name.length > 100) errors.push(`automod ${rule.key}: name must be 1–100 characters`);
		if (automodNames.has(rule.name)) errors.push(`automod ${rule.key}: name used twice`);
		automodNames.add(rule.name);
		if (rule.block !== undefined && typeof rule.block !== 'boolean') errors.push(`automod ${rule.key}: block must be true or false`);
		if (rule.block === false && rule.block_message) errors.push(`automod ${rule.key}: a rule that only alerts has no block_message`);
		if (!TRIGGERS.includes(rule.trigger)) errors.push(`automod ${rule.key}: trigger must be one of ${TRIGGERS.join(', ')}`);
		if (!channelKind(rule.alert_channel)) errors.push(`automod ${rule.key}: alert_channel must be a channel key`);
		if ((rule.block_message ?? '').length > LIMITS.blockMessage) errors.push(`automod ${rule.key}: block_message over ${LIMITS.blockMessage} characters`);
		if (rule.timeout || rule.kick || rule.ban) errors.push(`automod ${rule.key}: this tool never times out, kicks or bans members`);
		const keywords = rule.keywords ?? [];
		if (keywords.length > LIMITS.keywords) errors.push(`automod ${rule.key}: more than ${LIMITS.keywords} keywords`);
		for (const word of keywords) if (!word || word.length > LIMITS.keywordLength) errors.push(`automod ${rule.key}: keyword "${word}" must be 1–${LIMITS.keywordLength} characters`);
		const regex = rule.regex ?? [];
		if (regex.length > LIMITS.regex) errors.push(`automod ${rule.key}: more than ${LIMITS.regex} regex patterns`);
		for (const pattern of regex) if (!pattern || pattern.length > LIMITS.regexLength) errors.push(`automod ${rule.key}: regex over ${LIMITS.regexLength} characters`);
		const allow = rule.allow_list ?? [];
		if (allow.length > LIMITS.allowList) errors.push(`automod ${rule.key}: more than ${LIMITS.allowList} allow_list entries`);
		for (const word of allow) if (!word || word.length > LIMITS.keywordLength) errors.push(`automod ${rule.key}: allow_list entry "${word}" must be 1–${LIMITS.keywordLength} characters`);
		if (rule.trigger === 'keyword' && !keywords.length && !regex.length) errors.push(`automod ${rule.key}: a keyword rule needs keywords or regex`);
		if (rule.trigger === 'keyword_preset') for (const preset of rule.presets ?? []) if (!PRESETS.includes(preset)) errors.push(`automod ${rule.key}: unknown preset ${preset}`);
		if (rule.trigger === 'mention_spam' && !(rule.mention_total_limit >= 1 && rule.mention_total_limit <= LIMITS.mentionTotal)) errors.push(`automod ${rule.key}: mention_total_limit must be 1–${LIMITS.mentionTotal}`);
		if ((rule.exempt_roles ?? []).length > LIMITS.exemptRoles) errors.push(`automod ${rule.key}: more than ${LIMITS.exemptRoles} exempt roles`);
		if ((rule.exempt_channels ?? []).length > LIMITS.exemptChannels) errors.push(`automod ${rule.key}: more than ${LIMITS.exemptChannels} exempt channels`);
		for (const key of rule.exempt_roles ?? []) if (keys.get(key) !== 'role') errors.push(`automod ${rule.key}: ${key} is not a role key`);
		for (const key of rule.exempt_channels ?? []) if (!channelKind(key)) errors.push(`automod ${rule.key}: ${key} is not a channel key`);
	}

	if (config.webhook) {
		const { name, channel } = config.webhook;
		if (!name || name.length > LIMITS.webhookName || /discord|clyde/i.test(name)) errors.push('webhook.name must be 1–80 characters without "discord" or "clyde"');
		if (!channelKind(channel)) errors.push('webhook.channel must be a channel key');
		if (!config.webhook.secret_file) errors.push('webhook.secret_file is required');
	}

	if (config.patch_notes) {
		const { ping_role: pingRole, publish } = config.patch_notes;
		if (pingRole !== undefined && keys.get(pingRole) !== 'role') errors.push(`patch_notes.ping_role: ${pingRole} is not a role key`);
		if (publish !== undefined && typeof publish !== 'boolean') errors.push('patch_notes.publish must be true or false');
		if (publish && !config.webhook) errors.push('patch_notes.publish needs the webhook section (its channel is the one published)');
	}

	for (const event of config.events ?? []) {
		claim(event.key, 'event', `event ${event.name}`);
		if (!event.name || event.name.length > LIMITS.eventName) errors.push(`event ${event.key}: name must be 1–${LIMITS.eventName} characters`);
		if (!event.description || event.description.length > LIMITS.eventDescription) errors.push(`event ${event.key}: description must be 1–${LIMITS.eventDescription} characters`);
		if (!channelKind(event.channel)) errors.push(`event ${event.key}: channel must be a voice channel key`);
		if (!WEEKDAYS.includes(event.weekday)) errors.push(`event ${event.key}: weekday must be one of ${WEEKDAYS.join(', ')}`);
		if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(event.time ?? '')) errors.push(`event ${event.key}: time must be HH:MM`);
		if (!(event.duration_minutes > 0 && event.duration_minutes <= 24 * 60)) errors.push(`event ${event.key}: duration_minutes must be 1–1440`);
		if (!['weekly', 'once'].includes(event.repeat)) errors.push(`event ${event.key}: repeat must be weekly or once`);
		if (typeof event.approved !== 'boolean') errors.push(`event ${event.key}: approved must be true or false`);
		try {
			new Intl.DateTimeFormat('en-US', { timeZone: event.time_zone });
		} catch {
			errors.push(`event ${event.key}: unknown time_zone ${event.time_zone}`);
		}
	}
	// Voice targets: checked after every channel is known.
	const voice = new Set();
	for (const category of config.categories ?? []) for (const channel of category.channels ?? []) if (channel.type === 'voice') voice.add(channel.key);
	for (const event of config.events ?? []) if (channelKind(event.channel) && !voice.has(event.channel)) errors.push(`event ${event.key}: ${event.channel} is not a voice channel`);

	for (const [field, key] of Object.entries(config.guild_proposals ?? {})) if (!channelKind(key)) errors.push(`guild_proposals.${field}: ${key} is not a channel key`);
	return errors;
}
