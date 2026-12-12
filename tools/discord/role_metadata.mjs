#!/usr/bin/env node
// Registers the Huy hiệu Discord metadata (PD-107) on the UITERS Discord application. Dry-run by default: it reads the
// application's current list and prints what it would write. `--apply` writes the list (Discord replaces the whole
// list in one PUT). Uses the bot token from tools/discord/.env; prints no token.
//
//   node tools/discord/role_metadata.mjs            dry-run
//   node tools/discord/role_metadata.mjs --apply    write the five records
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { createRestClient, readOnly } from './lib/discord.mjs';
import { loadEnvFile } from './lib/env.mjs';
import { describeError } from './lib/log.mjs';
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
		write(`ERROR    metadata: ${problems.join('; ')}`);
		return 1;
	}
	let client = deps.client;
	if (!client) {
		if (!deps.env) loadEnvFile(join(TOOL_DIR, '.env'));
		const token = ((deps.env ?? process.env).DISCORD_BOT_TOKEN ?? '').trim();
		if (token.split('.').length !== 3) {
			write('ERROR    DISCORD_BOT_TOKEN is not set or does not look like a bot token');
			return 1;
		}
		client = await createRestClient(token);
	}
	const rest = args.apply ? client : readOnly(client);
	try {
		const app = await rest.get('/applications/@me');
		const route = `/applications/${app.id}/role-connections/metadata`;
		const live = await rest.get(route);
		if (sameMetadata(live, ROLE_METADATA)) {
			write(`SKIP     role-connection metadata: ${ROLE_METADATA.length} records already registered`);
			return 0;
		}
		for (const record of ROLE_METADATA) write(`${args.apply ? 'DONE    ' : 'CREATE  '} metadata ${record.key} (type ${record.type})`);
		if (!args.apply) {
			write(`Dry-run: would replace ${live.length} record(s) with ${ROLE_METADATA.length}. Run with --apply.`);
			return 2;
		}
		await rest.put(route, { body: ROLE_METADATA });
		write('MANUAL   In the Developer Portal → General Information set the Linked Roles Verification URL to the game\'s address, then add each role\'s requirements in Server Settings → Roles → Links (README.md).');
		return 0;
	} catch (error) {
		write(`ERROR    ${describeError(error)}`);
		return 1;
	}
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
	run(process.argv.slice(2)).then((code) => {
		process.exitCode = code;
	}, (error) => {
		process.stderr.write(`ERROR    ${error?.message ?? error}\n`);
		process.exitCode = 1;
	});
}
