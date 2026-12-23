// Reads the server as it is, with GET requests only. A section the bot may not read (403) is recorded as unavailable
// with the reason, so the planner can say what it could not check instead of guessing.
import { describeError } from './log.mjs';

export async function fetchState(client, guildId) {
	const state = { guildId, unavailable: {} };
	// These three are required: without them nothing can be planned.
	state.guild = await client.get(`/guilds/${guildId}`);
	state.botUser = await client.get('/users/@me');
	state.botMember = await client.get(`/guilds/${guildId}/members/${state.botUser.id}`);
	state.channels = await client.get(`/guilds/${guildId}/channels`);
	state.roles = await client.get(`/guilds/${guildId}/roles`);

	const optional = async (name, route, fallback) => {
		try {
			state[name] = await client.get(route);
		} catch (error) {
			state[name] = fallback;
			state.unavailable[name] = describeError(error);
		}
	};
	await optional('onboarding', `/guilds/${guildId}/onboarding`, null);
	await optional('automod', `/guilds/${guildId}/auto-moderation/rules`, []);
	await optional('webhooks', `/guilds/${guildId}/webhooks`, []);
	await optional('events', `/guilds/${guildId}/scheduled-events`, []);
	return state;
}

/**
 * Reads the bot's own recent messages in the channels that config seeds a message into (GET only), so the planner can
 * tell whether a Đậu Đậu embed is there and still says what config says. A channel is found by its pinned "id", the ID
 * an earlier apply saved, or its name. The message an earlier apply recorded is read by its ID, however many newer
 * messages the channel has; without a record, or when it was deleted (404), the last 50 messages are searched. Sets state.botMessages: channel ID → [{ id, embeds }], or null when the channel
 * could not be read (the bot lacks View Channel or Read Message History there).
 */
export async function fetchSeedMessages(client, config, state, saved = {}) {
	state.botMessages = {};
	const fold = (value) => String(value ?? '').normalize('NFC').trim().toLowerCase();
	for (const category of config.categories ?? []) {
		for (const entry of category.channels ?? []) {
			if (!entry.seed) continue;
			const wanted = entry.id ?? saved.ids?.[entry.key];
			const channel = wanted
				? state.channels.find((candidate) => candidate.id === wanted)
				: state.channels.find((candidate) => candidate.type !== 4 && fold(candidate.name) === fold(entry.name));
			if (!channel) continue;
			try {
				const recorded = await recordedMessage(client, channel.id, saved.seeded?.[entry.key]);
				const messages = recorded ? [recorded] : await client.get(`/channels/${channel.id}/messages`, { query: new URLSearchParams({ limit: '50' }) });
				state.botMessages[channel.id] = messages
					.filter((message) => message.author?.id === state.botUser.id)
					.map((message) => ({ id: message.id, embeds: message.embeds ?? [] }));
			} catch (error) {
				state.botMessages[channel.id] = null;
				state.unavailable[`messages in #${channel.name}`] = describeError(error);
			}
		}
	}
	return state;
}

async function recordedMessage(client, channelId, messageId) {
	if (!messageId) return null;
	try {
		return await client.get(`/channels/${channelId}/messages/${messageId}`);
	} catch (error) {
		if (error.status === 404) return null;
		throw error;
	}
}

/** The parts of the state worth keeping before a write: no member list, no tokens (the Redactor strips them too). */
export function snapshotOf(state) {
	const guild = state.guild;
	return {
		taken_at: new Date().toISOString(),
		guild: {
			id: guild.id,
			name: guild.name,
			features: guild.features,
			verification_level: guild.verification_level,
			explicit_content_filter: guild.explicit_content_filter,
			default_message_notifications: guild.default_message_notifications,
			rules_channel_id: guild.rules_channel_id,
			public_updates_channel_id: guild.public_updates_channel_id,
			system_channel_id: guild.system_channel_id,
			icon: guild.icon,
		},
		bot: { id: state.botUser.id, username: state.botUser.username, nick: state.botMember.nick ?? null, roles: state.botMember.roles },
		channels: state.channels,
		roles: state.roles,
		onboarding: state.onboarding,
		automod: state.automod,
		webhooks: state.webhooks.map(({ token, url, ...webhook }) => webhook),
		events: state.events,
		unavailable: state.unavailable,
	};
}
