// Reads tools/discord/.env (if present) into process.env with Node's own loader, and checks the values this tool needs.
// Errors name the missing or malformed variable, never its value.
import { existsSync } from 'node:fs';

const SNOWFLAKE = /^\d{17,20}$/;
const WEBHOOK = /^https:\/\/(?:(?:ptb|canary)\.)?discord(?:app)?\.com\/api\/(?:v\d+\/)?webhooks\/\d{17,20}\/[\w-]{20,}$/;

export function loadEnvFile(path) {
	if (existsSync(path)) process.loadEnvFile(path);
}

/** The bot token and guild ID for setup.mjs; throws with the names of what is missing or malformed. */
export function setupEnv(env = process.env) {
	const problems = [];
	const token = (env.DISCORD_BOT_TOKEN ?? '').trim();
	const guildId = (env.DISCORD_GUILD_ID ?? '').trim();
	if (!token) problems.push('DISCORD_BOT_TOKEN is not set');
	else if (token.split('.').length !== 3) problems.push('DISCORD_BOT_TOKEN does not look like a bot token');
	if (!guildId) problems.push('DISCORD_GUILD_ID is not set');
	else if (!SNOWFLAKE.test(guildId)) problems.push('DISCORD_GUILD_ID is not a Discord ID (17 to 20 digits)');
	if (problems.length) throw new Error(problems.join('; '));
	return { token, guildId };
}

/** The patch-note webhook URL, or null when it is not configured; throws when it is set but malformed. */
export function webhookEnv(env = process.env) {
	const url = (env.DISCORD_PATCH_WEBHOOK_URL ?? '').trim();
	if (!url) return null;
	if (!WEBHOOK.test(url)) throw new Error('DISCORD_PATCH_WEBHOOK_URL is not a Discord webhook URL');
	return url;
}
