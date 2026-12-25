// Builds the release the browser tests run against, as deploy/build.sh makes it for the players, from a copy of this
// checkout: an export writes into game/.godot, which other runs of this checkout may be using.
//   GODOT=<Godot 4.7.2 editor, with its export templates> node tests/e2e/build.mjs <out folder>
// Prints the folder with index.html, which UITERS_WEB_DIR takes (playwright.config.mjs builds one when it is not set).
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(import.meta.dirname, '../..');
// What deploy/build.sh reads.
const NEEDED = ['game', 'deploy', 'tools', 'docs'];

export function buildWeb(out) {
	if (!process.env.GODOT) throw new Error('GODOT is not set: the Godot 4.7.2 editor with its export templates');
	const copy = fs.mkdtempSync(path.join(os.tmpdir(), 'uiters-e2e-build-'));
	try {
		// A copy-on-write copy where the disk has one (APFS, btrfs), so it costs no space.
		const cp = process.platform === 'darwin' ? ['-Rc'] : ['-R', '--reflink=auto'];
		execFileSync('cp', [...cp, ...NEEDED.map((name) => path.join(ROOT, name)), copy]);
		const env = { ...process.env, UITERS_NO_BROTLI: '1' };
		const log = { cwd: copy, env, stdio: ['ignore', 2, 2] };
		execFileSync(env.GODOT, ['--headless', '--path', 'game', '--editor', '--quit'], log);
		execFileSync('bash', ['deploy/build.sh', path.resolve(out), 'e2e'], log);
	} finally {
		fs.rmSync(copy, { recursive: true, force: true });
	}
	return path.join(path.resolve(out), 'web');
}

// The real path: Node has resolved the links in this module's own, and /tmp is one on macOS.
if (process.argv[1] && fs.realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
	if (process.argv.length !== 3) {
		console.error('usage: GODOT=<editor> node tests/e2e/build.mjs <out folder>');
		process.exit(2);
	}
	console.log(buildWeb(process.argv[2]));
}
