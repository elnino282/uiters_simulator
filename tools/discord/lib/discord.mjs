// The REST client. setup.mjs talks to Discord only through an object with get/post/put/patch (no delete exists here):
// the real one wraps @discordjs/rest (official discord.js package; it waits out 429 rate limits and retries 5xx),
// tests pass a fake with the same shape. readOnly() is what a dry-run gets: every write throws before any network call.

export class DryRunWriteError extends Error {
	constructor(method, route) {
		super(`dry-run: refused ${method} ${route} (pass --apply to write)`);
		this.name = 'DryRunWriteError';
	}
}

const REASON = 'UITERS setup (tools/discord/setup.mjs)';

/** The real client. The import is dynamic so the rest of the tool (and its tests) needs no npm package. */
export async function createRestClient(token) {
	const { REST } = await import('@discordjs/rest');
	const rest = new REST({ version: '10', timeout: 15_000 }).setToken(token);
	const write = (method) => (route, options = {}) => rest[method](route, { reason: REASON, ...options });
	return {
		get: (route, options = {}) => rest.get(route, options),
		post: write('post'),
		put: write('put'),
		patch: write('patch'),
	};
}

/** Same reads, no writes. */
export function readOnly(client) {
	const refuse = (method) => async (route) => {
		throw new DryRunWriteError(method, route);
	};
	return {
		get: (route, options) => client.get(route, options),
		post: refuse('POST'),
		put: refuse('PUT'),
		patch: refuse('PATCH'),
		delete: refuse('DELETE'),
	};
}
