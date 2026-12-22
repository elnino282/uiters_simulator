// The planner: (config, server state, saved IDs) → findings and the CREATE actions to run, in dependency order.
// Pure: no network, no files. It never plans a change to something that exists: those become PROPOSE findings. The one
// exception is the bot's own seed message, which --apply-messages edits when its text differs from config (UPDATE).
// An existing item is compared with config (lib/drift.mjs); a difference that its "accepted" note covers is a SKIP.
//
// Matching, for every role, category and channel: (1) an "id" pinned in config, (2) the ID an earlier apply saved,
// (3) the name (NFC, case-insensitive) with the right type and category. Exactly one fit → SKIP; none → CREATE;
// anything else (wrong type, other category, several fits) → CONFLICT, and whatever depends on it is not created.
import { AUTOMOD_CAPS, LIMITS, TYPES, WEEKDAYS } from './config.mjs';
import { automodDrift, dangerousOf, norm, onboardingDrift, overwriteDrift, roleDrift } from './drift.mjs';
import { embedOf, mentionedKeys, sameEmbed } from './messages.mjs';
import { NEEDED, P, bitsOf, everyoneCan, guildPermissions, has, highestPosition, namesOf, permissionsIn } from './permissions.mjs';
import { nextWeekly } from './time.mjs';

const TRIGGER_TYPES = { keyword: 1, spam: 3, keyword_preset: 4, mention_spam: 5 };
const PRESET_TYPES = { profanity: 1, sexual_content: 2, slurs: 3 };
const ACCEPT = { text: [0, 5], announcement: [5, 0], forum: [15], voice: [2] };
const TYPE_NAMES = { 0: 'text', 2: 'voice', 4: 'category', 5: 'announcement', 13: 'stage', 15: 'forum', 16: 'media' };
const DISCORD_EPOCH = 1420070400000n;

/**
 * @param config   validated config.json
 * @param state    fetchState() result; with fetchSeedMessages() it also holds the bot's own messages (botMessages)
 * @param saved    the state file ({ ids, created, seeded, ... })
 * @param options  { now: ms, avatar: () => dataUri }
 * @returns { findings, actions, manual, onboardingProposal, existingIds }
 */
export function buildPlan(config, state, saved, options = {}) {
	const now = options.now ?? Date.now();
	const guildId = state.guildId;
	const findings = [];
	const actions = [];
	const manual = [];
	const note = (level, text) => findings.push({ level, text });
	const refs = new Map(); // key → { status: 'existing' | 'new' | 'blocked', id?, why?, overwrites?, isPublic? }
	const savedIds = saved.ids ?? {};
	const createdByTool = new Set(saved.created ?? []);

	// ---- Preflight -------------------------------------------------------------------------------------------------
	const botRoles = state.botMember.roles ?? [];
	const botPerms = guildPermissions(guildId, state.roles, botRoles);
	const botTop = highestPosition(state.roles, botRoles);
	const everyonePerms = state.roles.find((role) => role.id === guildId)?.permissions ?? '0';
	const features = new Set(state.guild.features ?? []);
	const community = features.has('COMMUNITY');
	const news = features.has('NEWS') || community;
	if ((botPerms & P.ADMINISTRATOR) === P.ADMINISTRATOR) {
		note('WARNING', 'the bot has Administrator: remove it from the bot role (this tool needs only the permissions listed in README "Bot permissions")');
	}
	const blocked = {};
	for (const [part, names] of Object.entries(NEEDED)) {
		const missing = names.filter((name) => !has(botPerms, name));
		if (missing.length) blocked[part] = missing;
	}
	// An ERROR for each item that cannot be written for lack of a permission (none when that part has no work).
	const lacks = (part, label) => {
		if (!blocked[part]) return false;
		note('ERROR', `${label}: the bot lacks ${blocked[part].join(', ')} (README "Bot permissions")`);
		return true;
	};
	if (!community) {
		note('WARNING', 'the server is not a Community server: forums, announcement channels and onboarding need it');
		manual.push(`Enable Community: Server Settings → Enable Community (needs Administrator; set verification level Low or higher, scan media from all members, rules channel #${configChannelName(config, 'ch_rules')}, community updates #${configChannelName(config, 'ch_mod_chat')}). Then run the dry-run again.`);
	}
	for (const [section, why] of Object.entries(state.unavailable ?? {})) note('WARNING', `could not read ${section} (${why}): it is left alone`);

	const describeChannel = (channel) => `#${channel.name} (${TYPE_NAMES[channel.type] ?? `type ${channel.type}`})`;
	const channelName = (id) => state.channels.find((channel) => channel.id === id)?.name ?? null;

	// One PROPOSE per difference of an existing item, or a SKIP when config's "accepted" note covers it.
	const report = (item, label, drifts) => {
		for (const { aspect, text } of drifts) {
			const reason = item.accepted?.[aspect];
			if (reason) note('SKIP', `${label}: ${text}; accepted: ${reason}`);
			else note('PROPOSE', `${label}: ${text}`);
		}
	};
	const pinned = (item, label, existing) => {
		if (!item.id) note('PROPOSE', `${label}: pin "id": "${existing.id}" for ${item.key} in config.json, so that a rename in Discord cannot make --apply create a second one`);
	};

	// ---- Roles -----------------------------------------------------------------------------------------------------
	const selfAssignable = new Set();
	for (const prompt of config.onboarding?.prompts ?? []) for (const option of prompt.options) for (const key of option.roles ?? []) selfAssignable.add(key);
	let roleCount = state.roles.length;
	const knownRoles = new Set([guildId, ...botRoles]);
	for (const role of config.roles ?? []) {
		const label = `role ${role.name}`;
		const found = matchOne(role, state.roles, savedIds, (candidate) => norm(candidate.name) === norm(role.name));
		if (found.conflict) {
			note('CONFLICT', `${label}: ${found.conflict}`);
			refs.set(role.key, { status: 'blocked', why: 'conflict' });
			continue;
		}
		if (found.item) {
			const existing = found.item;
			knownRoles.add(existing.id);
			// Discord marks a role managed once it has a Links requirement, which is what a linked role is for.
			const linked = role.group === 'linked' && 'guild_connections' in (existing.tags ?? {});
			if (existing.managed && !linked) {
				note('CONFLICT', `${label}: "${existing.name}" is managed by an integration`);
				refs.set(role.key, { status: 'blocked', why: 'managed role', id: existing.id });
				continue;
			}
			const dangerous = dangerousOf(existing);
			if (selfAssignable.has(role.key) && dangerous.length) {
				note('CONFLICT', `${label}: has ${dangerous.join(', ')}, so onboarding will not offer it (remove those permissions by hand)`);
				refs.set(role.key, { status: 'blocked', why: 'role has permissions', id: existing.id });
				continue;
			}
			if (selfAssignable.has(role.key) && existing.position >= botTop) {
				note('CONFLICT', `${label}: sits above the bot's highest role, so onboarding cannot hand it out (drag the bot role above it)`);
				refs.set(role.key, { status: 'blocked', why: 'above the bot', id: existing.id });
				continue;
			}
			note('SKIP', `${label} exists (${existing.id})`);
			pinned(role, label, existing);
			report(role, label, roleDrift(role, existing));
			refs.set(role.key, { status: 'existing', id: existing.id });
			continue;
		}
		if (role.verified === false) {
			note('WARNING', `${label} is not verified (${role.source}): not created until "verified": true`);
			refs.set(role.key, { status: 'blocked', why: 'unverified' });
			continue;
		}
		if (lacks('roles', label)) {
			refs.set(role.key, { status: 'blocked', why: 'no permission' });
			continue;
		}
		if (++roleCount > LIMITS.roles) {
			note('CONFLICT', `${label}: the server would pass Discord's ${LIMITS.roles}-role limit`);
			refs.set(role.key, { status: 'blocked', why: 'limit' });
			continue;
		}
		refs.set(role.key, { status: 'new' });
		const body = { name: role.name, permissions: '0', hoist: Boolean(role.hoist), mentionable: false };
		if (role.color) body.colors = { primary_color: parseInt(role.color.slice(1), 16) };
		note('CREATE', `${label}${role.group ? ` [${role.group}]` : ''}, no permissions`);
		actions.push({ key: role.key, gate: 'apply', label, method: 'post', route: () => `/guilds/${guildId}/roles`, body: () => body, records: true });
	}

	const everyoneRole = state.roles.find((role) => role.id === guildId);
	if (everyoneRole && dangerousOf(everyoneRole).length) note('PROPOSE', `role @everyone: has ${dangerousOf(everyoneRole).join(', ')}: remove (Server Settings → Roles → Default Permissions)`);
	for (const role of state.roles) {
		if (knownRoles.has(role.id) || !dangerousOf(role).length) continue;
		if (role.managed) {
			// Another bot's role: config cannot hold it, and an admin chose its permissions when adding the bot.
			if (dangerousOf(role).includes('ADMINISTRATOR')) note('PROPOSE', `role "${role.name}" (${role.id}) belongs to an integration and has ADMINISTRATOR: give it only the permissions it needs (Server Settings → Roles), or remove the integration (Server Settings → Integrations)`);
			continue;
		}
		note('PROPOSE', `role "${role.name}" (${role.id}) is not in config and has ${dangerousOf(role).join(', ')}: remove them, or add the role to config.json (Server Settings → Roles)`);
	}

	// ---- Overwrites -------------------------------------------------------------------------------------------------
	// Config overwrites → API overwrites, resolved at apply time. Returns { problem } when a target is unusable or a bit
	// cannot be set by the bot (Discord: only permissions the bot has in the guild can be allowed or denied).
	const planOverwrites = (list) => {
		const targets = [];
		for (const overwrite of list ?? []) {
			const allow = bitsOf(overwrite.allow);
			const deny = bitsOf(overwrite.deny);
			const missing = namesOf((allow | deny) & ~botPerms);
			if (missing.length && !has(botPerms, 'ADMINISTRATOR')) return { problem: `the bot cannot set ${missing.join(', ')} in an overwrite it does not hold itself` };
			if (overwrite.target === '@everyone') targets.push({ id: () => guildId, type: 0, allow, deny });
			else if (overwrite.target === '@bot') targets.push({ id: () => state.botUser.id, type: 1, allow, deny });
			else {
				const ref = refs.get(overwrite.target);
				if (!ref || ref.status === 'blocked') return { problem: `role ${overwrite.target} is not available (${ref?.why ?? 'unknown'})` };
				targets.push({ id: (ids) => ids.get(overwrite.target), type: 0, allow, deny });
			}
		}
		return {
			everyone: (list ?? []).find((o) => o.target === '@everyone'),
			bits: targets.reduce((bits, t) => bits | t.allow | t.deny, 0n),
			build: (ids) => targets.map((t) => ({ id: t.id(ids), type: t.type, allow: String(t.allow), deny: String(t.deny) })),
		};
	};
	// `reported`: the "@everyone can see it" PROPOSE was printed, so View Channel is not repeated.
	const permissionDrift = (list, raw, reported = false) => overwriteDrift(
		reported ? (list ?? []).map((o) => (o.target === '@everyone' ? { ...o, deny: o.deny.filter((name) => name !== 'VIEW_CHANNEL') } : o)) : list,
		raw ?? [],
		{ guildId, everyonePerms, bot: { ids: [state.botUser.id, ...botRoles] }, roles: state.roles, roleId: (key) => refs.get(key)?.id ?? null },
	);
	const reportPermissions = (label, drift, where) => {
		if (drift.length) note('PROPOSE', `${label} permissions: ${drift.join('; ')} (${where} → Permissions)`);
	};
	const isPrivateRaw = (overwrites) => !everyoneCan(guildId, everyonePerms, overwrites, ['VIEW_CHANNEL']);

	// ---- Categories and channels ----------------------------------------------------------------------------------
	let channelCount = state.channels.length;
	const plannedChannels = new Map(); // key → { overwritesPlan or raw overwrites } for onboarding checks
	for (const category of config.categories ?? []) {
		const label = `category ${category.name}`;
		const found = matchOne(category, state.channels, savedIds, (c) => c.type === 4 && norm(c.name) === norm(category.name), (c) => c.type === 4);
		let parent;
		if (found.conflict) {
			note('CONFLICT', `${label}: ${found.conflict}`);
			parent = { status: 'blocked', why: 'conflict' };
		} else if (found.item) {
			const isPublic = category.private && !isPrivateRaw(found.item.permission_overwrites);
			if (isPublic) note('PROPOSE', `${label} exists but @everyone can see it: deny View Channel for @everyone by hand (private channels inside will not be created until then)`);
			note('SKIP', `${label} exists (${found.item.id})`);
			pinned(category, label, found.item);
			report(category, label, nameDrift(category, found.item, 'Edit Category → Overview'));
			reportPermissions(label, permissionDrift(category.overwrites, found.item.permission_overwrites, isPublic), 'Edit Category');
			const raw = found.item.permission_overwrites ?? [];
			// Whether a channel that copies these permissions would not get what config says.
			const differs = category.overwrites ? permissionDrift(category.overwrites, raw).length > 0 : raw.length > 0;
			parent = { status: 'existing', id: found.item.id, raw, isPublic, differs };
		} else if (lacks('channels', label)) {
			parent = { status: 'blocked', why: 'no permission' };
		} else {
			const overwrites = planOverwrites(category.overwrites);
			if (overwrites.problem) {
				note('CONFLICT', `${label}: ${overwrites.problem}`);
				parent = { status: 'blocked', why: 'overwrites' };
			} else if (++channelCount > LIMITS.channels) {
				note('CONFLICT', `${label}: the server would pass Discord's ${LIMITS.channels}-channel limit`);
				parent = { status: 'blocked', why: 'limit' };
			} else {
				note('CREATE', `${label}${category.private ? ' (private)' : ''}`);
				parent = { status: 'new', overwrites };
				actions.push({
					key: category.key, gate: 'apply', label, method: 'post', records: true,
					route: () => `/guilds/${guildId}/channels`,
					body: (ids) => ({ name: category.name, type: 4, permission_overwrites: overwrites.build(ids) }),
				});
			}
		}
		refs.set(category.key, parent);
		let children = parent.status === 'existing' ? state.channels.filter((c) => c.parent_id === parent.id).length : 0;

		for (const channel of category.channels ?? []) {
			const chLabel = channel.type === 'voice' ? `voice "${channel.name}"` : `${channel.type} #${channel.name}`;
			let wanted = channel.type;
			if (channel.type === 'forum' && !community) {
				note('WARNING', `${chLabel}: forums need a Community server; not created`);
				manual.push(`Create forum #${channel.name} (or run this tool again) once Community is on; tags: ${(channel.tags ?? []).join(', ')}.`);
				refs.set(channel.key, { status: 'blocked', why: 'needs Community' });
				continue;
			}
			if (channel.type === 'announcement' && !news) {
				note('WARNING', `#${channel.name}: announcement channels need Community; it will be a text channel`);
				wanted = 'text';
			}
			const found = matchOne(channel, state.channels, savedIds, (c) => c.type !== 4 && norm(c.name) === norm(channel.name), (c) => c.type !== 4);
			if (found.conflict) {
				note('CONFLICT', `${chLabel}: ${found.conflict}`);
				refs.set(channel.key, { status: 'blocked', why: 'conflict' });
				continue;
			}
			if (found.item) {
				const existing = found.item;
				if (!ACCEPT[channel.type].includes(existing.type)) {
					note('CONFLICT', `${chLabel}: ${describeChannel(existing)} exists with another type`);
					refs.set(channel.key, { status: 'blocked', why: 'type', id: existing.id });
					continue;
				}
				const expectedParent = parent.status === 'existing' ? parent.id : null;
				if (parent.status !== 'existing' || existing.parent_id !== expectedParent) {
					const where = existing.parent_id ? `category ${channelName(existing.parent_id) ?? existing.parent_id}` : 'no category';
					note('CONFLICT', `${chLabel}: #${existing.name} exists under ${where}, config wants ${category.name} (move it by hand, or pin its "id" in config)`);
					refs.set(channel.key, { status: 'blocked', why: 'category', id: existing.id });
					continue;
				}
				const isPublic = Boolean(channel.private) && !isPrivateRaw(existing.permission_overwrites);
				if (isPublic) note('PROPOSE', `${chLabel} exists but @everyone can see it: make it private by hand`);
				const drifts = nameDrift(channel, existing, 'Edit Channel → Overview');
				if (channel.type === 'announcement' && existing.type === 0 && news) drifts.push({ aspect: 'type', text: 'exists as a text channel: convert it to an announcement channel (Edit Channel → Overview)' });
				if (channel.topic && String(existing.topic ?? '').trim() !== channel.topic.trim()) {
					drifts.push({ aspect: 'topic', text: `the ${channel.type === 'forum' ? 'post guidelines are' : 'topic is'} ${existing.topic ? 'different' : 'empty'}, config has "${channel.topic}" (Edit Channel → Overview)` });
				}
				if (channel.type === 'forum') {
					const have = new Set((existing.available_tags ?? []).map((tag) => norm(tag.name)));
					const missingTags = (channel.tags ?? []).filter((tag) => !have.has(norm(tag)));
					if (missingTags.length) drifts.push({ aspect: 'tags', text: `add tags ${missingTags.join(', ')} (${(existing.available_tags ?? []).length}/${LIMITS.forumTags} used) by hand` });
				}
				note('SKIP', `${chLabel} exists (${existing.id})`);
				pinned(channel, chLabel, existing);
				report(channel, chLabel, drifts);
				reportPermissions(chLabel, permissionDrift(channel.overwrites ?? category.overwrites, existing.permission_overwrites, isPublic), 'Edit Channel');
				refs.set(channel.key, { status: 'existing', id: existing.id, isPublic, raw: existing.permission_overwrites ?? [] });
				plannedChannels.set(channel.key, { raw: existing.permission_overwrites ?? [] });
				continue;
			}
			if (parent.status === 'blocked') {
				note('CONFLICT', `${chLabel}: its category ${category.name} is not available (${parent.why})`);
				refs.set(channel.key, { status: 'blocked', why: 'category' });
				continue;
			}
			if (lacks('channels', chLabel)) {
				refs.set(channel.key, { status: 'blocked', why: 'no permission' });
				continue;
			}
			// Overwrites: the channel's own, else its category's (new: from config; existing: copied, i.e. synced).
			let overwrites;
			let rawCopy = null;
			if (channel.overwrites) overwrites = planOverwrites(channel.overwrites);
			else if (parent.status === 'new') overwrites = parent.overwrites;
			else {
				rawCopy = parent.raw.map(({ id, type, allow, deny }) => ({ id, type, allow, deny }));
				const bits = rawCopy.reduce((sum, o) => sum | BigInt(o.allow) | BigInt(o.deny), 0n);
				const missing = namesOf(bits & ~botPerms);
				overwrites = missing.length && !has(botPerms, 'ADMINISTRATOR')
					? { problem: `the category's permissions include ${missing.join(', ')}, which the bot does not hold` }
					: { bits, build: () => rawCopy };
			}
			if (overwrites.problem) {
				note('CONFLICT', `${chLabel}: ${overwrites.problem}`);
				refs.set(channel.key, { status: 'blocked', why: 'overwrites' });
				continue;
			}
			if (channel.private) {
				const privateNow = channel.overwrites || parent.status === 'new' ? isPrivateConfig(channel.overwrites ?? category.overwrites) : isPrivateRaw(rawCopy);
				if (!privateNow) {
					note('CONFLICT', `${chLabel}: must be private but category ${category.name} is visible to @everyone; not created`);
					refs.set(channel.key, { status: 'blocked', why: 'not private' });
					continue;
				}
			}
			if (++channelCount > LIMITS.channels || ++children > LIMITS.perCategory) {
				note('CONFLICT', `${chLabel}: Discord's channel limit (${LIMITS.channels} per server, ${LIMITS.perCategory} per category) would be passed`);
				refs.set(channel.key, { status: 'blocked', why: 'limit' });
				continue;
			}
			const effective = rawCopy ?? everyoneOverwrite(channel.overwrites ?? category.overwrites ?? [], guildId);
			const access = !everyoneCan(guildId, everyonePerms, effective, ['VIEW_CHANNEL']) ? 'hidden from @everyone'
				: everyoneCan(guildId, everyonePerms, effective, ['SEND_MESSAGES']) ? '@everyone can send' : '@everyone can read, not send';
			const copied = rawCopy && parent.differs ? `; WARNING: it copies the live permissions of ${category.name}, which differ from config: fix the category first` : '';
			// Discord documents that a channel edit may set only bits the bot has in the guild or the parent, and does not say
			// whether creating a channel follows the category too.
			const parentRaw = parent.raw ?? configOverwrites(category.overwrites, { '@everyone': guildId, '@bot': state.botUser.id });
			const lacking = has(botPerms, 'ADMINISTRATOR') ? [] : namesOf(overwrites.bits & ~permissionsIn(botPerms, parentRaw, guildId, botRoles, state.botUser.id));
			const refusable = lacking.length ? `; WARNING: Discord may refuse it, because the bot lacks ${lacking.join(', ')} in ${category.name}: if it does, create the channel by hand` : '';
			note('CREATE', `${wanted === channel.type ? chLabel : `text #${channel.name}`} in ${category.name}${channel.private ? ' (private)' : ''}: ${access}${copied}${refusable}`);
			refs.set(channel.key, { status: 'new' });
			plannedChannels.set(channel.key, { config: channel.overwrites ?? (parent.status === 'new' ? category.overwrites : null), raw: rawCopy });
			const type = TYPES[wanted];
			actions.push({
				key: channel.key, gate: 'apply', label: chLabel, method: 'post', records: true,
				route: () => `/guilds/${guildId}/channels`,
				body: (ids) => {
					const body = { name: channel.name, type, parent_id: ids.get(category.key), permission_overwrites: overwrites.build(ids) };
					if (channel.topic && type !== 2) body.topic = channel.topic;
					if (type === 15) {
						body.available_tags = (channel.tags ?? []).map((name) => ({ name }));
						body.default_forum_layout = 1;
						body.default_sort_order = 0;
					}
					return body;
				},
			});
		}
	}

	// ---- Seed messages ---------------------------------------------------------------------------------------------
	// A new channel gets its message with --apply. In a channel that exists, only the bot's own message is ever touched,
	// and only with --apply-messages: edited when its text differs from config, posted when the bot has none there.
	const nameOfKey = (key) => configChannelName(config, key);
	const existingId = (key) => (refs.get(key)?.status === 'existing' ? refs.get(key).id : null);
	for (const category of config.categories ?? []) {
		for (const channel of category.channels ?? []) {
			if (!channel.seed) continue;
			const ref = refs.get(channel.key);
			if (!ref || ref.status === 'blocked') continue;
			const message = config.messages[channel.seed];
			const label = `message "${message.title}" in #${channel.name}`;
			const body = (ids) => ({
				embeds: [embedOf(message, config.branding, (key) => ids.get(key), nameOfKey)],
				allowed_mentions: { parse: [] },
			});
			const post = (gate) => actions.push({
				key: channel.key, gate, label: `message in #${channel.name}`, method: 'post', seed: true,
				route: (ids) => `/channels/${ids.get(channel.key)}/messages`, body,
			});
			const mine = ref.status === 'existing' ? state.botMessages?.[ref.id] : undefined;
			if (mine === null) continue; // unreadable: the WARNING above says why, nothing is planned blind
			if (mine === undefined) {
				// A new channel, or a caller that did not read the channel's messages: post once, in channels of this tool only.
				if (saved.seeded?.[channel.key]) {
					note('SKIP', `message ${channel.seed} in #${channel.name}: already posted`);
					continue;
				}
				if (ref.status === 'existing' && !createdByTool.has(channel.key)) {
					note('SKIP', `message ${channel.seed}: #${channel.name} was not created by this tool, nothing is posted there`);
					continue;
				}
				if (lacks('messages', `message in #${channel.name}`)) continue;
				note('CREATE', label);
				post('apply');
				continue;
			}
			const posted = mine.find((candidate) => candidate.id === saved.seeded?.[channel.key])
				?? mine.find((candidate) => candidate.embeds[0]?.title === message.title);
			if (posted) {
				// A mention of a channel that this run still has to create can only be resolved after it exists.
				const pending = mentionedKeys(message.description).some((key) => refs.get(key)?.status === 'new');
				if (!pending && sameEmbed(posted.embeds[0], embedOf(message, config.branding, existingId, nameOfKey))) {
					note('SKIP', `${label}: up to date (${posted.id})`);
					continue;
				}
				if (lacks('messages', `message in #${channel.name}`)) continue;
				note('UPDATE', `${label}: the bot's own message differs from config (needs --apply-messages)`);
				actions.push({
					key: channel.key, gate: 'messages', label: `update message in #${channel.name}`, method: 'patch', seed: true,
					route: () => `/channels/${ref.id}/messages/${posted.id}`, body,
				});
				continue;
			}
			if (lacks('messages', `message in #${channel.name}`)) continue;
			if (createdByTool.has(channel.key) && !saved.seeded?.[channel.key]) {
				note('CREATE', label);
				post('apply');
			} else {
				note('CREATE', `${label}: the bot has no message there (needs --apply-messages)`);
				post('messages');
			}
		}
	}

	// ---- Onboarding -------------------------------------------------------------------------------------------------
	let onboardingProposal = null;
	if (config.onboarding) {
		const proposal = onboardingFromConfig(config, refs);
		onboardingProposal = proposal.readable;
		const existing = state.onboarding;
		if ('onboarding' in (state.unavailable ?? {})) {
			manual.push('Onboarding could not be read: set it up by hand from reports/onboarding-proposal.json.');
		} else if (!community) {
			note('WARNING', 'onboarding needs a Community server: not written (proposal saved)');
		} else if (existing && (existing.enabled || (existing.prompts ?? []).length || (existing.default_channel_ids ?? []).length)) {
			note('SKIP', `onboarding is already set up (${(existing.prompts ?? []).length} questions${existing.enabled ? ', enabled' : ''}): not changed`);
			report(config.onboarding, 'onboarding', onboardingDrift(config.onboarding, existing, refs, {
				roleName: (id) => state.roles.find((role) => role.id === id)?.name ?? id,
				channelName: (id) => {
					const live = state.channels.find((channel) => channel.id === id);
					return !live ? id : live.type === 4 ? `category ${live.name}` : `#${live.name}`;
				},
				configName: (key) => (config.roles ?? []).find((role) => role.key === key)?.name ?? `#${configChannelName(config, key)}`,
			}));
		} else if (saved.onboarding_written) {
			note('SKIP', 'onboarding was written by an earlier apply');
		} else if (!lacks('onboarding', 'onboarding')) {
			for (const dropped of proposal.dropped) note('WARNING', `onboarding: ${dropped}`);
			const defaults = (config.onboarding.default_channels ?? []).filter((key) => refs.get(key)?.status !== 'blocked');
			const open = defaults.filter((key) => {
				const planned = plannedChannels.get(key) ?? {};
				const raw = planned.config ? everyoneOverwrite(planned.config, guildId) : planned.raw ?? [];
				return everyoneCan(guildId, everyonePerms, raw, ['VIEW_CHANNEL', 'SEND_MESSAGES']);
			});
			if (defaults.length < 7 || open.length < 5) {
				note('WARNING', `onboarding: ${defaults.length} default channels, ${open.length} where everyone can talk; Discord needs 7 and 5 before it can be enabled`);
			}
			note('CREATE', `onboarding: ${proposal.prompts.length} questions, ${defaults.length} default channels, mode ${config.onboarding.mode}, enabled: ${config.onboarding.enabled} (an admin turns it on after review)`);
			actions.push({
				key: 'onboarding', gate: 'apply', label: 'onboarding', method: 'put', onboarding: true,
				route: () => `/guilds/${guildId}/onboarding`,
				body: (ids) => proposal.build(ids, defaults),
			});
		}
		if (!features.has('MEMBER_VERIFICATION_GATE_ENABLED')) manual.push('Rules Screening (Discord has no public API for it): Server Settings → Access → Server Rules: turn it on and add the rules from config.json messages.msg_rules, one per line, pasted (not typed through a Vietnamese input method).');
		if (!existing?.enabled) manual.push('Onboarding: review the questions in Server Settings → Onboarding, then switch it on (this tool leaves it off).');
	}

	// ---- AutoMod -----------------------------------------------------------------------------------------------------
	const usedSlots = {};
	for (const rule of state.automod ?? []) {
		const trigger = Object.keys(TRIGGER_TYPES).find((name) => TRIGGER_TYPES[name] === rule.trigger_type);
		if (trigger) (usedSlots[trigger] ??= []).push(rule.name);
	}
	for (const rule of config.automod ?? []) {
		const label = `automod "${rule.name}"`;
		if ('automod' in (state.unavailable ?? {})) continue;
		// Where Discord allows one rule of a trigger, that rule is the one to compare, whatever its name.
		const existing = (state.automod ?? []).find((r) => r.name === rule.name)
			?? (AUTOMOD_CAPS[rule.trigger] === 1 ? (state.automod ?? []).find((r) => r.trigger_type === TRIGGER_TYPES[rule.trigger]) : undefined);
		if (rule.create === false) {
			note('SKIP', `${label}: off in config`);
			if (existing?.enabled) report(rule, label, [{ aspect: 'enabled', text: `config keeps it off, but the server's ${rule.trigger} rule "${existing.name}" is on: switch it off, or accept it in config (Server Settings → AutoMod)` }]);
			continue;
		}
		if (existing) {
			const named = existing.name === rule.name ? `exists (${existing.id})` : `Discord allows 1 ${rule.trigger} rule and "${existing.name}" is it (${existing.id})`;
			note('SKIP', `${label}${existing.name === rule.name ? ' ' : ': '}${named}; existing AutoMod rules are never changed`);
			const alertRef = refs.get(rule.alert_channel);
			report(rule, label, automodDrift(rule, existing, { alertId: alertRef?.id, alertName: configChannelName(config, rule.alert_channel) }));
			continue;
		}
		const used = usedSlots[rule.trigger] ?? [];
		if (used.length >= AUTOMOD_CAPS[rule.trigger]) {
			note('PROPOSE', `${label}: Discord allows ${AUTOMOD_CAPS[rule.trigger]} ${rule.trigger} rule(s) and "${used.join('", "')}" uses it; merge by hand if wanted`);
			continue;
		}
		const alert = refs.get(rule.alert_channel);
		if (!alert || alert.status === 'blocked' || alert.isPublic) {
			note('CONFLICT', `${label}: alert channel ${rule.alert_channel} is not available or not private`);
			continue;
		}
		if (lacks('automod', label)) continue;
		const exemptRoles = (rule.exempt_roles ?? []).filter((key) => refs.get(key)?.status !== 'blocked');
		const exemptChannels = (rule.exempt_channels ?? []).filter((key) => refs.get(key)?.status !== 'blocked');
		(usedSlots[rule.trigger] ??= []).push(rule.name);
		note('CREATE', `${label} (${rule.trigger}): ${rule.block === false ? 'only' : 'block the message and'} alert #${configChannelName(config, rule.alert_channel)}; no timeout, kick or ban`);
		actions.push({
			key: rule.key, gate: 'apply', label, method: 'post',
			route: () => `/guilds/${guildId}/auto-moderation/rules`,
			body: (ids) => automodBody(rule, ids, exemptRoles, exemptChannels),
		});
	}

	// ---- Patch-note webhook -------------------------------------------------------------------------------------------
	if (config.webhook && !('webhooks' in (state.unavailable ?? {}))) {
		const { channel, name } = config.webhook;
		const ref = refs.get(channel);
		const label = `webhook "${name}" in #${configChannelName(config, channel)}`;
		const existing = ref?.status === 'existing'
			? state.webhooks.find((w) => w.channel_id === ref.id && (w.id === saved.webhook_id || w.name === name))
			: null;
		if (existing) note('SKIP', `${label} exists (${existing.id})`);
		else if (!ref || ref.status === 'blocked') note('CONFLICT', `${label}: the channel is not available`);
		else if (!lacks('webhook', label)) {
			note('CREATE', `${label}; its URL goes to ${config.webhook.secret_file} (chmod 600), never to the log`);
			actions.push({
				key: 'webhook', gate: 'apply', label, method: 'post', webhook: true,
				route: (ids) => `/channels/${ids.get(channel)}/webhooks`,
				body: () => ({ name, avatar: options.avatar ? options.avatar() : null }),
			});
		}
	}

	// ---- Scheduled events ------------------------------------------------------------------------------------------
	for (const event of config.events ?? []) {
		const label = `event "${event.name}"`;
		if ('events' in (state.unavailable ?? {})) break;
		const existing = (state.events ?? []).find((e) => e.name === event.name && [1, 2].includes(e.status));
		if (existing) {
			note('SKIP', `${label} exists (${existing.id})`);
			continue;
		}
		if (!event.approved) {
			note('SKIP', `${label}: sample schedule not approved yet (set "approved": true after review)`);
			continue;
		}
		const ref = refs.get(event.channel);
		if (!ref || ref.status === 'blocked') {
			note('CONFLICT', `${label}: voice channel ${event.channel} is not available`);
			continue;
		}
		if (lacks('events', label)) continue;
		const start = nextWeekly(now, event.weekday, event.time, event.time_zone);
		const end = start + event.duration_minutes * 60_000;
		note('CREATE', `${label}: ${event.repeat === 'weekly' ? `every ${event.weekday}` : 'once'} ${event.time} ${event.time_zone}, first ${new Date(start).toISOString()} (needs --apply-events)`);
		actions.push({
			key: event.key, gate: 'events', label, method: 'post',
			route: () => `/guilds/${guildId}/scheduled-events`,
			body: (ids) => {
				const body = {
					name: event.name,
					description: event.description,
					channel_id: ids.get(event.channel),
					entity_type: 2,
					privacy_level: 2,
					scheduled_start_time: new Date(start).toISOString(),
					scheduled_end_time: new Date(end).toISOString(),
				};
				if (event.repeat === 'weekly') {
					body.recurrence_rule = { start: body.scheduled_start_time, frequency: 2, interval: 1, by_weekday: [WEEKDAYS.indexOf(event.weekday)] };
				}
				return body;
			},
		});
	}

	// ---- Đậu Đậu branding (server profile only) ------------------------------------------------------------------
	{
		const wantNick = config.branding.name;
		const nick = state.botMember.nick ?? null;
		// With no record of what was uploaded (a new checkout), an avatar that is there is taken as ours.
		const avatarOurs = state.botMember.avatar && (!saved.branding_avatar || state.botMember.avatar === saved.branding_avatar);
		const body = {};
		if (nick !== wantNick) body.nick = wantNick;
		if (!avatarOurs) body.avatar = true;
		if (!Object.keys(body).length) note('SKIP', `bot server profile: already "${wantNick}" with a server avatar`);
		else if (!lacks('branding', 'bot server profile')) {
			const changes = [];
			if (body.nick) changes.push(`nickname "${nick ?? state.botUser.username}" → "${wantNick}"`);
			if (body.avatar) changes.push(state.botMember.avatar ? 'replace the server avatar with Đậu Đậu' : 'server avatar → Đậu Đậu');
			note('CREATE', `bot server profile: ${changes.join(', ')}; global name and avatar unchanged (needs --apply-branding)`);
			actions.push({
				key: 'branding', gate: 'branding', label: 'bot server profile', method: 'patch', branding: true,
				route: () => `/guilds/${guildId}/members/@me`,
				body: () => ({ ...(body.nick ? { nick: wantNick } : {}), ...(body.avatar ? { avatar: options.avatar ? options.avatar() : null } : {}) }),
			});
		}
	}

	// ---- Guild settings: proposals only --------------------------------------------------------------------------
	const fields = { rules_channel: 'rules_channel_id', public_updates_channel: 'public_updates_channel_id', system_channel: 'system_channel_id' };
	for (const [field, key] of Object.entries(config.guild_proposals ?? {})) {
		const ref = refs.get(key);
		if (!ref || ref.status === 'blocked') continue;
		const current = state.guild[fields[field]];
		if (ref.status === 'existing' && current === ref.id) continue;
		note('PROPOSE', `server setting ${field.replace(/_/g, ' ')}: #${configChannelName(config, key)}${current ? ` (now #${channelName(current) ?? current})` : ''}; change it in Server Settings`);
	}
	const powerless = (config.roles ?? []).filter((role) => {
		if (role.group !== 'management' || role.accepted?.no_permissions) return false;
		const live = state.roles.find((candidate) => candidate.id === refs.get(role.key)?.id);
		return !live || BigInt(live.permissions) === 0n;
	});
	if (powerless.length) manual.push(`Give the management roles their permissions by hand (this tool creates every role with none; none yet: ${powerless.map((role) => role.name).join(', ')}): Moderator → Manage Messages, Moderate Members, Manage Threads; Developer and Founder as you decide. Keep the bot role above every role it should hand out.`);
	if (!state.guild.icon) manual.push('Server icon and the Developer Portal app icon: upload the Đậu Đậu avatar by hand if wanted.');
	const existingIds = new Map([...refs].filter(([, ref]) => ref.status === 'existing').map(([key, ref]) => [key, ref.id]));
	return { findings, actions, manual, onboardingProposal, existingIds };
}

/** Config overwrites of the targets in `ids` (target → live ID), in the API's shape. */
function configOverwrites(list, ids) {
	return (list ?? []).filter((o) => o.target in ids).map((o) => ({ id: ids[o.target], allow: String(bitsOf(o.allow)), deny: String(bitsOf(o.deny)) }));
}

function everyoneOverwrite(list, guildId) {
	return configOverwrites(list, { '@everyone': guildId });
}

function nameDrift(item, existing, where) {
	return norm(existing.name) === norm(item.name) ? [] : [{ aspect: 'name', text: `is named "${existing.name}": rename it, or change config (${where})` }];
}

function isPrivateConfig(list) {
	return (list ?? []).some((o) => o.target === '@everyone' && (o.deny ?? []).includes('VIEW_CHANNEL'));
}

function configChannelName(config, key) {
	for (const category of config.categories ?? []) for (const channel of category.channels ?? []) if (channel.key === key) return channel.name;
	return key;
}

/**
 * Finds the one existing item for a config entry. `fits` is the name/type test; `sameKind` limits pinned and saved IDs
 * to the right kind (a category ID cannot bind a channel). Returns { item }, { conflict } or {} (absent).
 */
function matchOne(entry, items, savedIds, fits, sameKind = () => true) {
	if (entry.id) {
		const item = items.find((candidate) => candidate.id === entry.id);
		if (!item) return { conflict: `pinned id ${entry.id} is not on the server` };
		if (!sameKind(item)) return { conflict: `pinned id ${entry.id} is another kind of item` };
		return { item };
	}
	const savedId = savedIds[entry.key];
	if (savedId) {
		const item = items.find((candidate) => candidate.id === savedId);
		if (item && sameKind(item)) return { item };
	}
	const matches = items.filter(fits);
	if (matches.length > 1) return { conflict: `${matches.length} items have this name (${matches.map((m) => m.id).join(', ')}); pin one with "id"` };
	if (matches.length === 1) return { item: matches[0] };
	return {};
}

/** Onboarding from config: options that point at blocked roles or channels are left out (with a note). */
function onboardingFromConfig(config, refs) {
	const dropped = [];
	const prompts = [];
	const usable = (key) => refs.get(key) && refs.get(key).status !== 'blocked';
	for (const prompt of config.onboarding.prompts ?? []) {
		const options = [];
		for (const option of prompt.options) {
			const bad = [...(option.roles ?? []), ...(option.channels ?? [])].filter((key) => !usable(key));
			if (bad.length) {
				dropped.push(`option "${option.title}" left out (${bad.join(', ')} not available)`);
				continue;
			}
			options.push(option);
		}
		if (!options.length) {
			dropped.push(`question "${prompt.title}" left out (no usable option)`);
			continue;
		}
		prompts.push({ ...prompt, options });
	}
	const build = (ids, defaults) => {
		let counter = 0n;
		const base = (BigInt(Date.now()) - DISCORD_EPOCH) << 22n;
		const snowflake = () => String(base + counter++);
		return {
			prompts: prompts.map((prompt) => ({
				id: snowflake(),
				type: prompt.type === 'dropdown' ? 1 : 0,
				title: prompt.title,
				single_select: Boolean(prompt.single_select),
				required: Boolean(prompt.required),
				in_onboarding: prompt.in_onboarding !== false,
				options: prompt.options.map((option) => ({
					id: snowflake(),
					title: option.title,
					...(option.description ? { description: option.description } : {}),
					...(option.emoji ? { emoji_name: option.emoji } : {}),
					role_ids: (option.roles ?? []).map((key) => ids.get(key)),
					channel_ids: (option.channels ?? []).map((key) => ids.get(key)),
				})),
			})),
			default_channel_ids: defaults.map((key) => ids.get(key)),
			enabled: Boolean(config.onboarding.enabled),
			mode: config.onboarding.mode,
		};
	};
	const readable = {
		note: 'Proposed onboarding for the UITERS server (keys refer to tools/discord/config.json). Set up by hand if the tool did not write it.',
		mode: config.onboarding.mode,
		default_channels: config.onboarding.default_channels,
		prompts: config.onboarding.prompts,
		left_out: dropped,
	};
	return { prompts, build, dropped, readable };
}

function automodBody(rule, ids, exemptRoles, exemptChannels) {
	const actions = [];
	if (rule.block !== false) actions.push({ type: 1, metadata: rule.block_message ? { custom_message: rule.block_message } : {} });
	actions.push({ type: 2, metadata: { channel_id: ids.get(rule.alert_channel) } });
	const metadata = {};
	if (rule.trigger === 'keyword') {
		metadata.keyword_filter = rule.keywords ?? [];
		metadata.regex_patterns = rule.regex ?? [];
		metadata.allow_list = rule.allow_list ?? [];
	} else if (rule.trigger === 'keyword_preset') {
		metadata.presets = (rule.presets ?? []).map((name) => PRESET_TYPES[name]);
		metadata.allow_list = rule.allow_list ?? [];
	} else if (rule.trigger === 'mention_spam') {
		metadata.mention_total_limit = rule.mention_total_limit;
		metadata.mention_raid_protection_enabled = Boolean(rule.mention_raid_protection);
	}
	return {
		name: rule.name,
		event_type: 1,
		trigger_type: TRIGGER_TYPES[rule.trigger],
		trigger_metadata: metadata,
		actions,
		enabled: true,
		exempt_roles: exemptRoles.map((key) => ids.get(key)),
		exempt_channels: exemptChannels.map((key) => ids.get(key)),
	};
}
