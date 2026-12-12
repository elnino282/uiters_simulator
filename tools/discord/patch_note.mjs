#!/usr/bin/env node
// Posts one Đậu Đậu patch note to the patch-notes channel (ch_patch_notes) after a production release went live and passed its health check.
// deploy/deploy.sh calls it after activate.sh succeeds; a failure here never touches the live release.
//
//   node tools/discord/patch_note.mjs --version <release> --sha <commit> [--prev-sha <commit>] [--notes <file>] [--dry-run]
//
// The pull requests merged since the previous release (--prev-sha, else the last SHA in the ledger) are listed; --notes
// adds an opening paragraph (Vietnamese, written by the team). One note per commit SHA: the ledger
// (~/.config/uiters/discord_patch_notes.json, or $UITERS_PATCH_LEDGER) makes a second call for the same SHA a no-op.
// Needs no npm package (Node's fetch). Exit 0: sent, skipped or not configured; 1: not sent because of an error.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { loadEnvFile, webhookEnv } from './lib/env.mjs';
import { Logger, describeError } from './lib/log.mjs';
import { GIT_FORMAT, buildPayload, lastSent, parseChanges, readLedger, recordSent, sendWebhook } from './lib/patch_note.mjs';
import { Redactor } from './lib/redact.mjs';

const TOOL_DIR = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(TOOL_DIR, '../..');
const SHA = /^[0-9a-f]{40}$/;
const USAGE = 'usage: node tools/discord/patch_note.mjs --version <release> --sha <40-hex commit> [--prev-sha <commit>] [--notes <file>] [--dry-run]';

/** @param deps for tests: { env, write, fetch, git, now, ledgerPath } */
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
				'prev-sha': { type: 'string' },
				notes: { type: 'string' },
				'dry-run': { type: 'boolean', default: false },
			},
		}).values;
	} catch (error) {
		write(`${error.message}\n${USAGE}`);
		return 1;
	}
	if (!args.version || !SHA.test(args.sha ?? '') || (args['prev-sha'] && !SHA.test(args['prev-sha']))) {
		write(USAGE);
		return 1;
	}
	const env = deps.env ?? (loadEnvFile(join(TOOL_DIR, '.env')), process.env);
	let url;
	try {
		url = webhookEnv(env);
	} catch (error) {
		logger.log('ERROR', `patch note not sent: ${error.message}`);
		return 1;
	}
	if (url) redactor.add(url).add(url.split('/').at(-1));
	if (!url && !args['dry-run']) {
		logger.log('WARNING', 'patch note not sent: DISCORD_PATCH_WEBHOOK_URL is not set (tools/discord/.env)');
		return 0;
	}

	const ledgerPath = deps.ledgerPath ?? env.UITERS_PATCH_LEDGER ?? join(homedir(), '.config/uiters/discord_patch_notes.json');
	const ledger = readLedger(ledgerPath);
	if (ledger.sent[args.sha]) {
		logger.log('SKIP', `patch note for ${args.sha.slice(0, 7)} was already sent (${ledger.sent[args.sha].version})`);
		return 0;
	}

	const git = deps.git ?? ((gitArgs) => execFileSync('git', gitArgs, { cwd: REPO, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
	const isAncestor = (older) => {
		try {
			git(['merge-base', '--is-ancestor', older, args.sha]);
			return true;
		} catch {
			return false;
		}
	};
	let range;
	const since = [args['prev-sha'], lastSent(ledger)].find((candidate) => candidate && candidate !== args.sha && isAncestor(candidate));
	if (since) range = [`${since}..${args.sha}`];
	else {
		logger.log('WARNING', 'no earlier release to compare with: listing the last 10 changes');
		range = ['-n', '10', args.sha];
	}
	let changes;
	try {
		changes = parseChanges(git(['log', '--first-parent', `--format=${GIT_FORMAT}`, ...range]));
	} catch (error) {
		logger.log('ERROR', `patch note not sent: git log failed (${error.message})`);
		return 1;
	}
	let notes = '';
	if (args.notes) {
		try {
			notes = readFileSync(args.notes, 'utf8');
		} catch (error) {
			logger.log('ERROR', `patch note not sent: cannot read ${args.notes} (${error.message})`);
			return 1;
		}
	}
	if (!changes.length && !notes.trim()) {
		logger.log('SKIP', `no merged pull request since the previous release and no --notes: nothing to announce for ${args.sha.slice(0, 7)}`);
		return 0;
	}
	const config = JSON.parse(readFileSync(join(TOOL_DIR, 'config.json'), 'utf8'));
	const now = deps.now ?? Date.now();
	const payload = buildPayload({ version: args.version, sha: args.sha, changes, notes, branding: config.branding, now });
	if (args['dry-run']) {
		write(JSON.stringify(payload, null, '\t'));
		logger.log('INFO', `dry-run: ${changes.length} change(s), nothing sent`);
		return 0;
	}
	try {
		const id = await sendWebhook(url, payload, deps.fetch ?? fetch);
		recordSent(ledgerPath, ledger, args.sha, { version: args.version, message_id: id ?? null, at: new Date(now).toISOString() });
		logger.log('DONE', `patch note for ${args.version} posted (${changes.length} change(s))`);
		return 0;
	} catch (error) {
		logger.log('ERROR', `patch note not sent: ${describeError(error)} (the release itself is live)`);
		return 1;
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
