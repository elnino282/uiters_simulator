// Runs the planned CREATE actions in order. Each created ID is saved at once (state file), so a run that stops halfway
// resumes cleanly: the next plan finds those items by ID. The first API error stops the run; nothing is retried here
// beyond what @discordjs/rest does itself (429s waited out, 5xx retried).
import { chmodSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import { describeError } from './log.mjs';

export function readSaved(path) {
	if (!existsSync(path)) return { ids: {}, created: [], seeded: {} };
	const saved = JSON.parse(readFileSync(path, 'utf8'));
	return { ids: {}, created: [], seeded: {}, ...saved };
}

export function writeJson(path, value, mode = 0o644) {
	mkdirSync(dirname(path), { recursive: true });
	const tmp = `${path}.tmp`;
	writeFileSync(tmp, `${JSON.stringify(value, null, '\t')}\n`, { mode });
	renameSync(tmp, path);
	chmodSync(path, mode);
}

/**
 * @param actions   plan actions
 * @param gates     { apply, branding, events }: which kinds of action may run
 * @param context   { client, logger, redactor, saved, savePath, existingIds: Map, writeSecret(url) }
 * @returns { applied, failed }
 */
export async function applyActions(actions, gates, context) {
	const { client, logger, redactor, saved, savePath } = context;
	const ids = new Map(context.existingIds);
	for (const [key, id] of Object.entries(saved.ids ?? {})) if (!ids.has(key)) ids.set(key, id);
	const persist = () => writeJson(savePath, saved);
	let applied = 0;
	for (const action of actions) {
		if (!gates[action.gate]) continue;
		let result;
		try {
			result = await client[action.method](action.route(ids), { body: action.body(ids) });
		} catch (error) {
			logger.log('ERROR', `${action.label}: ${describeError(error)}; stopped here (${applied} change(s) applied and saved; run again to resume)`);
			return { applied, failed: action };
		}
		if (action.webhook) {
			// The token is a secret: register it before anything about this result is logged, keep it out of the state.
			redactor.add(result.token);
			const url = `https://discord.com/api/webhooks/${result.id}/${result.token}`;
			redactor.add(url);
			context.writeSecret(url);
			saved.webhook_id = result.id;
		}
		if (action.records) {
			ids.set(action.key, result.id);
			saved.ids[action.key] = result.id;
			if (!saved.created.includes(action.key)) saved.created.push(action.key);
		}
		if (action.seed) saved.seeded[action.key] = result.id;
		if (action.onboarding) saved.onboarding_written = true;
		if (action.branding && result.avatar) saved.branding_avatar = result.avatar;
		persist();
		applied++;
		logger.log('DONE', `${action.label}${result.id && !action.branding ? ` (${result.id})` : ''}`);
	}
	return { applied, failed: null };
}
