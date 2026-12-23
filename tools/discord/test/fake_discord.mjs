// An in-memory Discord guild with the REST shape setup.mjs uses (get/post/put/patch). Records every call. A message can
// be edited by its author only, and a list holds the last 50 messages, as on Discord.
import { invitePermissions, P } from '../lib/permissions.mjs';

export const GUILD = '100000000000000001';
export const BOT = '100000000000000002';
export const BOT_ROLE = '100000000000000003';
export const TOKEN = 'MTAwMDAwMDAwMDAwMDAwMDAy.GfakeT.abcdefghijklmnopqrstuvwxyz0123456789AB';
export const WEBHOOK_TOKEN = 'whTOKEN-abcdefghijklmnopqrstuvwxyz-0123456789';

export class FakeApiError extends Error {
	constructor(status, code, message) {
		super(message);
		this.status = status;
		this.code = code;
		this.rawError = { message, code };
	}
}

export class FakeDiscord {
	constructor(options = {}) {
		this.calls = [];
		this.next = 200000000000000000n;
		this.failures = options.failures ?? []; // [{ method, match: RegExp, error, times }]
		this.unavailable = options.unavailable ?? {};
		this.guild = {
			id: GUILD,
			name: 'UITERS test',
			features: options.features ?? ['COMMUNITY', 'NEWS'],
			rules_channel_id: null,
			public_updates_channel_id: null,
			system_channel_id: null,
		};
		const botPermissions = options.botPermissions ?? invitePermissions();
		this.roles = [
			{ id: GUILD, name: '@everyone', position: 0, permissions: String(options.everyonePermissions ?? (P.VIEW_CHANNEL | P.SEND_MESSAGES | P.READ_MESSAGE_HISTORY)), managed: false },
			{ id: BOT_ROLE, name: 'UITERS Bot', position: 10, permissions: String(botPermissions), managed: true },
			...(options.roles ?? []),
		];
		this.channels = options.channels ?? [];
		this.member = { roles: [BOT_ROLE], nick: options.nick ?? null, avatar: options.avatar ?? null };
		this.onboarding = options.onboarding ?? { guild_id: GUILD, prompts: [], default_channel_ids: [], enabled: false, mode: 0 };
		this.automod = options.automod ?? [];
		this.webhooks = options.webhooks ?? [];
		this.events = options.events ?? [];
		this.messages = options.messages ?? []; // [{ id, channel_id, author: { id }, embeds }]
		this.unreadable = new Set(options.unreadable ?? []); // channel IDs whose messages the bot may not read
	}

	id() {
		this.next += 1n;
		return String(this.next);
	}

	writes() {
		return this.calls.filter((call) => call.method !== 'get');
	}

	fail(method, route) {
		for (const failure of this.failures) {
			if (failure.method === method && failure.match.test(route) && failure.times > 0) {
				failure.times--;
				throw failure.error;
			}
		}
	}

	async get(route) {
		this.calls.push({ method: 'get', route });
		this.fail('get', route);
		const section = (name, value) => {
			if (this.unavailable[name]) throw new FakeApiError(403, 50013, 'Missing Permissions');
			return structuredClone(value);
		};
		if (route === `/guilds/${GUILD}`) return structuredClone(this.guild);
		if (route === '/users/@me') return { id: BOT, username: 'uiters-bot' };
		if (route === `/guilds/${GUILD}/members/${BOT}`) return structuredClone(this.member);
		if (route === `/guilds/${GUILD}/channels`) return structuredClone(this.channels);
		if (route === `/guilds/${GUILD}/roles`) return structuredClone(this.roles);
		if (route === `/guilds/${GUILD}/onboarding`) return section('onboarding', this.onboarding);
		if (route === `/guilds/${GUILD}/auto-moderation/rules`) return section('automod', this.automod);
		if (route === `/guilds/${GUILD}/webhooks`) return section('webhooks', this.webhooks);
		if (route === `/guilds/${GUILD}/scheduled-events`) return section('events', this.events);
		const match = route.match(/^\/channels\/(\d+)\/messages(?:\/(\d+))?$/);
		if (match) {
			if (this.unreadable.has(match[1])) throw new FakeApiError(403, 50001, 'Missing Access');
			const inChannel = this.messages.filter((message) => message.channel_id === match[1]).reverse();
			if (!match[2]) return structuredClone(inChannel.slice(0, 50));
			const message = inChannel.find((candidate) => candidate.id === match[2]);
			if (!message) throw new FakeApiError(404, 10008, 'Unknown Message');
			return structuredClone(message);
		}
		throw new FakeApiError(404, 10003, `unknown route ${route}`);
	}

	async post(route, { body } = {}) {
		this.calls.push({ method: 'post', route, body });
		this.fail('post', route);
		if (route === `/guilds/${GUILD}/roles`) {
			const role = { id: this.id(), name: body.name, permissions: body.permissions, position: 1, managed: false, hoist: body.hoist, colors: body.colors };
			this.roles.push(role);
			return structuredClone(role);
		}
		if (route === `/guilds/${GUILD}/channels`) {
			const channel = { id: this.id(), guild_id: GUILD, ...structuredClone(body), parent_id: body.parent_id ?? null };
			if (channel.available_tags) channel.available_tags = channel.available_tags.map((tag) => ({ id: this.id(), ...tag }));
			this.channels.push(channel);
			return structuredClone(channel);
		}
		let match = route.match(/^\/channels\/(\d+)\/messages$/);
		if (match) {
			const message = { id: this.id(), channel_id: match[1], author: { id: BOT }, ...structuredClone(body) };
			this.messages.push(message);
			return message;
		}
		match = route.match(/^\/channels\/(\d+)\/webhooks$/);
		if (match) {
			const webhook = { id: this.id(), type: 1, channel_id: match[1], name: body.name, avatar: body.avatar ? 'avatarhash' : null, token: WEBHOOK_TOKEN };
			this.webhooks.push(webhook);
			return structuredClone(webhook);
		}
		if (route === `/guilds/${GUILD}/auto-moderation/rules`) {
			const rule = { id: this.id(), guild_id: GUILD, ...structuredClone(body) };
			this.automod.push(rule);
			return structuredClone(rule);
		}
		if (route === `/guilds/${GUILD}/scheduled-events`) {
			const event = { id: this.id(), guild_id: GUILD, status: 1, ...structuredClone(body) };
			this.events.push(event);
			return structuredClone(event);
		}
		throw new FakeApiError(404, 10003, `unknown route ${route}`);
	}

	async put(route, { body } = {}) {
		this.calls.push({ method: 'put', route, body });
		this.fail('put', route);
		if (route === `/guilds/${GUILD}/onboarding`) {
			this.onboarding = { guild_id: GUILD, ...structuredClone(body) };
			return structuredClone(this.onboarding);
		}
		throw new FakeApiError(404, 10003, `unknown route ${route}`);
	}

	async patch(route, { body } = {}) {
		this.calls.push({ method: 'patch', route, body });
		this.fail('patch', route);
		if (route === `/guilds/${GUILD}/members/@me`) {
			if ('nick' in body) this.member.nick = body.nick;
			if (body.avatar) this.member.avatar = 'guildavatarhash';
			return structuredClone({ ...this.member, user: { id: BOT } });
		}
		const match = route.match(/^\/channels\/(\d+)\/messages\/(\d+)$/);
		if (match) {
			const message = this.messages.find((candidate) => candidate.channel_id === match[1] && candidate.id === match[2]);
			if (!message) throw new FakeApiError(404, 10008, 'Unknown Message');
			if (message.author.id !== BOT) throw new FakeApiError(403, 50005, 'Cannot edit a message authored by another user');
			Object.assign(message, structuredClone(body));
			return structuredClone(message);
		}
		throw new FakeApiError(404, 10003, `unknown route ${route}`);
	}
}
