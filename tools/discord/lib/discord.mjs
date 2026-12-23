// The REST client. setup.mjs talks to Discord only through an object with get/post/put/patch (no delete exists here):
// the real one wraps @discordjs/rest (official discord.js package; it waits out 429 rate limits), tests pass a fake with
// the same shape. A read is retried after a 5xx or a timeout, a write never: Discord may have done it already. readOnly() is what a dry-run gets: every write throws before any network call.

export class DryRunWriteError extends Error {
	constructor(method, route) {
		super(`dry-run: refused ${method} ${route} (pass --apply to write)`);
		this.name = 'DryRunWriteError';
	}
}

const REASON = 'UITERS setup (tools/discord/setup.mjs)';

/**
 * The real client. The import is dynamic so the rest of the tool (and its tests) needs no npm package.
 * @param options  for tests: { api, timeout } (a localhost server)
 */
export async function createRestClient(token, options = {}) {
	const { REST } = await import('@discordjs/rest');
	const settings = { version: '10', timeout: 15_000, ...options };
	const rest = new REST(settings).setToken(token);
	const writer = new REST({ ...settings, retries: 0 }).setToken(token);
	const write = (method) => (route, options = {}) => writer[method](route, { reason: REASON, ...options });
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
