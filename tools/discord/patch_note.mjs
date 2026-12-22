#!/usr/bin/env node
// Posts one Đậu Đậu patch note to the patch-notes channel (ch_patch_notes) after a production release went live and passed its health check.
// deploy/deploy.sh calls it after activate.sh succeeds; a failure here never touches the live release.
//
//   node tools/discord/patch_note.mjs --version <release> --sha <commit> [--notes <file>] [--no-ping] [--resend] [--dry-run | --check]
//
// --notes is the "Có gì mới" part, written by the team for players in Vietnamese (short bullets). It is the whole
// note: nothing about code (pull request titles or numbers, decision IDs, the release or the commit) is posted, and
// notes that mention one are refused. Without notes nothing is posted. One note per commit SHA: the ledger
// (~/.config/uiters/discord_patch_notes.json, or $UITERS_PATCH_LEDGER) makes a second call for the same SHA a no-op,
// and refuses a text it already posted or one whose earlier attempt has an unknown result, unless --resend is passed.
// --check runs every test of a real run (notes, webhook, ledger) and posts nothing; deploy.sh calls it before the build.
// --no-ping posts without the role mention.
// config.json "patch_notes" adds two optional steps: "ping_role" mentions that one role (members chose it in onboarding)
// and "publish" sends the note on to the servers that follow the channel, which needs DISCORD_BOT_TOKEN and the bot's
// Manage Messages permission in that channel. A note that was posted but could not be published is still a success.
// Needs no npm package (Node's fetch). Exit 0: sent, skipped or not configured; 1: not sent because of an error, or an
// unknown result. With --check a missing webhook or missing notes are errors too.
import { readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { loadEnvFile, webhookEnv } from './lib/env.mjs';
import { Logger, describeError, unknownResult } from './lib/log.mjs';
import { readSaved } from './lib/apply.mjs';
import { buildPayload, checkLedgerWritable, configId, ledgerRefusal, notesProblem, publishMessage, readLedger, recordPending, sendWebhook, settle, textHash } from './lib/patch_note.mjs';
import { Redactor } from './lib/redact.mjs';

const TOOL_DIR = dirname(fileURLToPath(import.meta.url));
const SHA = /^[0-9a-f]{40}$/;
const USAGE = 'usage: node tools/discord/patch_note.mjs --version <release> --sha <40-hex commit> [--notes <file>] [--no-ping] [--resend] [--dry-run | --check]';

/** @param deps for tests: { env, write, fetch, now, ledgerPath, config, savedIds } */
export async function run(argv, deps = {}) {
	const write = deps.write ?? ((line) => process.stdout.write(`${line}\n`));
	const redactor = new Redactor();
	const logger = new Logger(redactor, write);
	let args;
	try {
		args = parseArgs({
			args: argv,
			options: {
				version: { type: 'string' },
				sha: { type: 'string' },
				notes: { type: 'string' },
				'dry-run': { type: 'boolean', default: false },
				check: { type: 'boolean', default: false },
				'no-ping': { type: 'boolean', default: false },
				resend: { type: 'boolean', default: false },
			},
		}).values;
	} catch (error) {
		write(`${error.message}\n${USAGE}`);
		return 1;
	}
	if (!args.version || !SHA.test(args.sha ?? '')) {
		write(USAGE);
		return 1;
	}
	const refuse = (text) => {
		logger.log('ERROR', `${args.check ? 'patch note check failed' : 'patch note not sent'}: ${text}`);
		return 1;
	};
	if (!args.notes && args.check) return refuse('no --notes');
	if (!args.notes) {
		logger.log('SKIP', 'no --notes (UITERS_PATCH_NOTES for deploy/deploy.sh): nothing posted, the note is written for players by hand');
		return 0;
	}
	let notes;
	try {
		notes = readFileSync(args.notes, 'utf8');
	} catch (error) {
		return refuse(`cannot read ${args.notes} (${error.message})`);
	}
	const problem = notesProblem(notes);
	if (problem) return refuse(problem);
	const env = deps.env ?? (loadEnvFile(join(TOOL_DIR, '.env')), process.env);
	let url;
	try {
		url = webhookEnv(env);
	} catch (error) {
		return refuse(error.message);
	}
	if (url) redactor.add(url).add(url.split('/').at(-1));
	if (!url && args.check) return refuse('DISCORD_PATCH_WEBHOOK_URL is not set (tools/discord/.env)');
	if (!url && !args['dry-run']) {
		logger.log('WARNING', 'patch note not sent: DISCORD_PATCH_WEBHOOK_URL is not set (tools/discord/.env)');
		return 0;
	}

	const ledgerPath = deps.ledgerPath ?? env.UITERS_PATCH_LEDGER ?? join(homedir(), '.config/uiters/discord_patch_notes.json');
	let ledger;
	try {
		ledger = readLedger(ledgerPath);
		if (args.check) checkLedgerWritable(ledgerPath);
	} catch (error) {
		return refuse(`the ledger ${ledgerPath} cannot be used (${error.message})`);
	}
	const hash = textHash(notes);
	const refusal = args.resend ? null : ledgerRefusal(ledger, args.sha, hash);
	if (refusal?.sent) {
		logger.log('SKIP', `patch note for ${args.sha.slice(0, 7)} was already sent (${refusal.sent.version})`);
		return 0;
	}
	if (refusal) return refuse(refusal.problem);

	const config = deps.config ?? JSON.parse(readFileSync(join(TOOL_DIR, 'config.json'), 'utf8'));
	const now = deps.now ?? Date.now();
	const options = config.patch_notes ?? {};
	const guildId = (env.DISCORD_GUILD_ID ?? '').trim();
	const savedIds = deps.savedIds ?? (guildId ? readSaved(join(TOOL_DIR, 'state', `${guildId}.json`)).ids : {});
	const pingRole = args['no-ping'] ? null : options.ping_role;
	const pingRoleId = pingRole ? configId(config, pingRole, savedIds) : null;
	if (pingRole && !pingRoleId) logger.log('WARNING', `no ping: the ID of role ${pingRole} is not known (pin its "id" in config.json)`);
	let payload;
	try {
		payload = buildPayload({ notes, branding: config.branding, now, pingRoleId });
	} catch (error) {
		return refuse(error.message);
	}
	if (args.check) {
		logger.log('INFO', `patch note check passed for ${args.version}: nothing sent`);
		return 0;
	}
	if (args['dry-run']) {
		write(JSON.stringify(payload, null, '\t'));
		logger.log('INFO', 'dry-run: nothing sent');
		return 0;
	}
	// Recorded before the POST: whatever stops the run from here on, a rerun knows that the note may be out.
	const entry = { version: args.version, at: new Date(now).toISOString(), text_sha256: hash };
	try {
		recordPending(ledgerPath, ledger, args.sha, entry);
	} catch (error) {
		return refuse(`the ledger ${ledgerPath} cannot be written (${error.message})`);
	}
	let id;
	try {
		id = await sendWebhook(url, payload, deps.fetch ?? fetch);
	} catch (error) {
		if (unknownResult(error)) {
			logger.log('ERROR', `patch note result UNKNOWN: ${describeError(error)}. Check #changelog first: if the note is there, do nothing (publish it by hand if needed); if not, run again with --resend (the release itself is live)`);
			return 1;
		}
		settle(ledgerPath, ledger, args.sha, null);
		return refuse(`${describeError(error)} (the release itself is live)`);
	}
	try {
		settle(ledgerPath, ledger, args.sha, { ...entry, message_id: id ?? null });
	} catch (error) {
		logger.log('WARNING', `patch note posted, but the ledger still has it as pending (${error.message}): do not resend it`);
	}
	logger.log('DONE', `patch note for ${args.version} posted${pingRoleId ? `, role ${pingRole} mentioned` : ''}`);
	if (options.publish) await publish(id);
	return 0;

	// The note is already posted and in the ledger: whatever happens here is a warning, never a failure.
	async function publish(messageId) {
		const botToken = (env.DISCORD_BOT_TOKEN ?? '').trim();
		const channelId = configId(config, config.webhook?.channel, savedIds);
		if (botToken) redactor.add(botToken);
		if (!botToken || !channelId || !messageId) {
			const missing = !botToken ? 'DISCORD_BOT_TOKEN is not set' : !channelId ? 'the channel ID is not known (pin its "id" in config.json)' : 'Discord returned no message ID';
			logger.log('WARNING', `patch note not published to following servers: ${missing}; publish it by hand in Discord`);
			return;
		}
		try {
			await publishMessage(botToken, channelId, messageId, deps.fetch ?? fetch);
			logger.log('DONE', 'patch note published to following servers');
		} catch (error) {
			logger.log('WARNING', `patch note not published to following servers: ${describeError(error)} (the bot needs Manage Messages in the channel); publish it by hand in Discord`);
		}
	}
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	run(process.argv.slice(2)).then((code) => {
		process.exitCode = code;
	}, (error) => {
		process.stderr.write(`ERROR    patch note not sent: ${new Redactor().text(error?.message ?? error)}\n`);
		process.exitCode = 1;
	});
}
