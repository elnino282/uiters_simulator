#!/usr/bin/env node
// Completes the UITERS Discord server from config.json. Dry-run by default: it only reads the server and prints what it
// would do. Writes need a flag, and only create what is missing; nothing existing is renamed, moved, re-permissioned
// or deleted. The one edit it makes is to the bot's own seed messages, with --apply-messages. See README.md.
//
//   node tools/discord/setup.mjs                    dry-run: read the server, print the plan, change nothing
//   node tools/discord/setup.mjs --apply            create missing roles, channels, onboarding, AutoMod, webhook
//   node tools/discord/setup.mjs --apply-messages   post or edit the bot's own seed messages in existing channels
//   node tools/discord/setup.mjs --apply-branding   set the bot's server nickname and avatar to Đậu Đậu
//   node tools/discord/setup.mjs --apply-events     create the scheduled events marked "approved": true
//   node tools/discord/setup.mjs --snapshot-only    save a snapshot of the server and stop
import { existsSync, readFileSync, writeFileSync, mkdirSync, chmodSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { applyActions, readSaved, writeJson } from './lib/apply.mjs';
import { validateConfig } from './lib/config.mjs';
import { createRestClient, readOnly } from './lib/discord.mjs';
import { loadEnvFile, setupEnv } from './lib/env.mjs';
import { fetchSeedMessages, fetchState, snapshotOf } from './lib/fetch_state.mjs';
import { Logger, describeError } from './lib/log.mjs';
import { invitePermissions } from './lib/permissions.mjs';
import { buildPlan } from './lib/plan.mjs';
import { avatarDataUri } from './lib/png.mjs';
import { Redactor } from './lib/redact.mjs';

export const TOOL_DIR = dirname(fileURLToPath(import.meta.url));
export const REPO = resolve(TOOL_DIR, '../..');

const USAGE = `usage: node tools/discord/setup.mjs [--apply] [--apply-messages] [--apply-branding] [--apply-events] [--snapshot-only] [--config <file>]
Without a flag nothing on the server changes. Invite permission integer: ${invitePermissions()}`;

/**
 * @param argv  command-line arguments
 * @param deps  for tests: { client, env, now, write, dirs: { state, snapshots, reports }, repo }
 * @returns the exit code (0 clean, 1 error, 2 conflicts, proposals, a part that could not be read or, in a dry-run,
 *          planned changes)
 */
export async function run(argv, deps = {}) {
	const write = deps.write ?? ((line) => process.stdout.write(`${line}\n`));
	let args;
	try {
		args = parseArgs({
			args: argv,
			options: {
				apply: { type: 'boolean', default: false },
				'apply-messages': { type: 'boolean', default: false },
				'apply-branding': { type: 'boolean', default: false },
				'apply-events': { type: 'boolean', default: false },
				'snapshot-only': { type: 'boolean', default: false },
				config: { type: 'string', default: join(TOOL_DIR, 'config.json') },
				help: { type: 'boolean', short: 'h', default: false },
			},
		}).values;
	} catch (error) {
		write(`${error.message}\n${USAGE}`);
		return 1;
	}
	if (args.help) {
		write(USAGE);
		return 0;
	}
	const repo = deps.repo ?? REPO;
	const dirs = { state: join(TOOL_DIR, 'state'), snapshots: join(TOOL_DIR, 'snapshots'), reports: join(TOOL_DIR, 'reports'), ...deps.dirs };
	const redactor = new Redactor();
	const logger = new Logger(redactor, write);

	let token;
	let guildId;
	try {
		if (!deps.env) loadEnvFile(join(TOOL_DIR, '.env'));
		({ token, guildId } = setupEnv(deps.env ?? process.env));
	} catch (error) {
		logger.log('ERROR', `${error.message} (copy tools/discord/.env.example to tools/discord/.env)`);
		return logger.summary();
	}
	redactor.add(token);

	let config;
	try {
		config = JSON.parse(readFileSync(args.config, 'utf8'));
	} catch (error) {
		logger.log('ERROR', `cannot read ${args.config}: ${error.message}`);
		return logger.summary();
	}
	const problems = validateConfig(config);
	if (problems.length) {
		for (const problem of problems) logger.log('ERROR', `config: ${problem}`);
		return logger.summary();
	}

	const gates = { apply: args.apply, messages: args['apply-messages'], branding: args['apply-branding'], events: args['apply-events'] };
	const writes = Object.values(gates).some(Boolean);
	const raw = deps.client ?? (await createRestClient(token));
	const client = writes && !args['snapshot-only'] ? raw : readOnly(raw);
	const mode = args['snapshot-only'] ? 'snapshot only' : writes ? `APPLY (${Object.entries(gates).filter(([, on]) => on).map(([gate]) => gate).join(', ')})` : 'dry-run (no change will be made)';
	logger.log('INFO', `mode: ${mode}`);

	let state;
	try {
		state = await fetchState(client, guildId);
	} catch (error) {
		logger.log('ERROR', `cannot read the server: ${describeError(error)} (is the bot in the server, and is DISCORD_GUILD_ID right?)`);
		return logger.summary();
	}
	logger.log('INFO', `server "${state.guild.name}" (${guildId}), bot ${state.botUser.username} (${state.botUser.id})`);

	const savePath = join(dirs.state, `${guildId}.json`);
	const saved = readSaved(savePath);
	await fetchSeedMessages(client, config, state, saved);
	let avatarCache = null;
	const avatar = () => (avatarCache ??= avatarDataUri(readFileSync(join(repo, config.branding.avatar_source)), config.branding.avatar_scale));
	const plan = buildPlan(config, state, saved, { now: deps.now ?? Date.now(), avatar });
	for (const finding of plan.findings) logger.log(finding.level, finding.text);

	if (plan.onboardingProposal) {
		const path = join(dirs.reports, 'onboarding-proposal.json');
		writeJson(path, plan.onboardingProposal);
		logger.log('INFO', `onboarding proposal written to ${relative(repo, path)}`);
	}

	if (writes || args['snapshot-only']) {
		const text = `${JSON.stringify(redactor.object(snapshotOf(state)), null, '\t')}\n`;
		if (redactor.leaks(text)) {
			logger.log('ERROR', 'the snapshot still holds a secret: not written, nothing applied');
			return logger.summary();
		}
		const path = join(dirs.snapshots, `${guildId}-${new Date(deps.now ?? Date.now()).toISOString().replace(/[:.]/g, '-')}.json`);
		mkdirSync(dirs.snapshots, { recursive: true });
		writeFileSync(path, text, { mode: 0o600 });
		chmodSync(path, 0o600);
		logger.log('INFO', `snapshot saved to ${relative(repo, path)} (chmod 600)`);
	}

	if (writes && !args['snapshot-only']) {
		const gated = plan.actions.filter((action) => !gates[action.gate]);
		const writeSecret = (url) => {
			const path = resolve(repo, config.webhook.secret_file);
			mkdirSync(dirname(path), { recursive: true });
			writeFileSync(path, `DISCORD_PATCH_WEBHOOK_URL=${url}\n`, { mode: 0o600 });
			chmodSync(path, 0o600);
			logger.log('INFO', `patch-note webhook URL saved to ${relative(repo, path)} (chmod 600): copy the line into tools/discord/.env on the deploy machine, then delete the file`);
		};
		await applyActions(plan.actions, gates, { client, logger, redactor, saved, savePath, existingIds: plan.existingIds, writeSecret });
		for (const action of gated) logger.log('INFO', `not applied: ${action.label} (needs --${action.gate === 'apply' ? 'apply' : `apply-${action.gate}`})`);
	} else if (plan.actions.length && !args['snapshot-only']) {
		logger.log('INFO', `dry-run: nothing was changed. ${plan.actions.length} change(s) planned; review them, then run with --apply (and --apply-messages / --apply-branding / --apply-events for those parts)`);
	}
	for (const step of plan.manual) logger.log('MANUAL', step);
	const code = logger.summary();
	if (code !== 0) return code;
	const planned = !writes && !args['snapshot-only'] && plan.actions.length > 0;
	return planned || Object.keys(state.unavailable).length ? 2 : 0;
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	run(process.argv.slice(2)).then((code) => {
		process.exitCode = code;
	}, (error) => {
		// Last resort: print the message only (a stack could hold request details), redacted by shape.
		process.stderr.write(`ERROR    ${new Redactor().text(error?.message ?? error)}\n`);
		process.exitCode = 1;
	});
}
