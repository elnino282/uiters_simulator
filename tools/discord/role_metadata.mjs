#!/usr/bin/env node
// Registers the Huy hiệu Discord metadata (PD-107) on the application the game server signs players in with (the
// VPS's DISCORD_CLIENT_ID, "UITERS SIMULATOR"), not on the community bot Đậu Đậu: Discord refuses the
// role_connections.write scope (invalid_scope) for an application without metadata. Dry-run by default: it reads the
// application's current list and prints what it would write. `--apply` writes the list (Discord replaces the whole
// list in one PUT). Uses that application's bot token, DISCORD_LINK_BOT_TOKEN in tools/discord/.env; prints no token.
//
//   node tools/discord/role_metadata.mjs            dry-run
//   node tools/discord/role_metadata.mjs --apply    write the five records
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { createRestClient, readOnly } from './lib/discord.mjs';
import { loadEnvFile } from './lib/env.mjs';
import { Logger, describeError, unknownResult } from './lib/log.mjs';
import { Redactor } from './lib/redact.mjs';
import { ROLE_METADATA, sameMetadata, validateRoleMetadata } from './lib/role_metadata.mjs';
import { TOOL_DIR } from './setup.mjs';

const USAGE = 'usage: node tools/discord/role_metadata.mjs [--apply]';

/**
 * @param argv  command-line arguments
 * @param deps  for tests: { client, write, env }
 * @returns 0 done or nothing to do, 1 error, 2 a change is pending (dry-run)
 */
export async function run(argv, deps = {}) {
	const write = deps.write ?? ((line) => process.stdout.write(`${line}\n`));
	const redactor = new Redactor();
	const logger = new Logger(redactor, write);
	let args;
	try {
		args = parseArgs({ args: argv, options: { apply: { type: 'boolean', default: false }, help: { type: 'boolean', short: 'h', default: false } } }).values;
	} catch (error) {
		write(`${error.message}\n${USAGE}`);
		return 1;
	}
	if (args.help) {
		write(USAGE);
		return 0;
	}
	const problems = validateRoleMetadata(ROLE_METADATA);
	if (problems.length) {
		logger.log('ERROR', `metadata: ${problems.join('; ')}`);
		return 1;
	}
	let client = deps.client;
	if (!client) {
		if (!deps.env) loadEnvFile(join(TOOL_DIR, '.env'));
		const token = ((deps.env ?? process.env).DISCORD_LINK_BOT_TOKEN ?? '').trim();
		if (token.split('.').length !== 3) {
			logger.log('ERROR', 'DISCORD_LINK_BOT_TOKEN is not set or does not look like a bot token: it is the bot token of the application the game signs players in with (DISCORD_CLIENT_ID), not Đậu Đậu\'s DISCORD_BOT_TOKEN');
			return 1;
		}
		redactor.add(token);
		client = await createRestClient(token);
	}
	const rest = args.apply ? client : readOnly(client);
	let writing = false;
	try {
		const app = await rest.get('/applications/@me');
		logger.log('INFO', `application: ${app.name}`);
		const route = `/applications/${app.id}/role-connections/metadata`;
		const live = await rest.get(route);
		if (sameMetadata(live, ROLE_METADATA)) {
			logger.log('SKIP', `role-connection metadata: ${ROLE_METADATA.length} records already registered`);
			return 0;
		}
		const list = (level) => {
			for (const record of ROLE_METADATA) logger.log(level, `metadata ${record.key} (type ${record.type})`);
		};
		if (!args.apply) {
			list('CREATE');
			write(`Dry-run: would replace ${live.length} record(s) with ${ROLE_METADATA.length}. Run with --apply.`);
			return 2;
		}
		writing = true;
		await rest.put(route, { body: ROLE_METADATA });
		list('DONE');
		logger.log('MANUAL', 'In the Developer Portal → this application → General Information set the Linked Roles Verification URL to the game\'s address, add the application to the server (no permissions), then add each role\'s requirements in Server Settings → Roles → Links (README.md).');
		return 0;
	} catch (error) {
		logger.log('ERROR', `${describeError(error)}${writing && unknownResult(error) ? '; unknown result: run the dry-run to see what is registered' : ''}`);
		return 1;
	}
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	run(process.argv.slice(2)).then((code) => {
		process.exitCode = code;
	}, (error) => {
		process.stderr.write(`ERROR    ${new Redactor().text(error?.message ?? error)}\n`);
		process.exitCode = 1;
	});
}
