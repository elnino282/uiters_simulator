// Before the first test: the release to test is there, built now when UITERS_WEB_DIR names none.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { buildWeb } from '../build.mjs';

const GAME = path.resolve(import.meta.dirname, '../../../game');
const DAY_MS = 24 * 3600_000;

/** Deletes what a run that was killed left behind (servers' folders, releases, copies of the checkout). */
function sweep() {
	for (const name of fs.readdirSync(os.tmpdir()).filter((each) => each.startsWith('uiters-e2e-'))) {
		const folder = path.join(os.tmpdir(), name);
		try {
			const age = Date.now() - (fs.statSync(folder, { throwIfNoEntry: false })?.mtimeMs ?? Date.now());
			if (age > DAY_MS) fs.rmSync(folder, { recursive: true, force: true });
		} catch (error) {
			console.log(`could not delete the old ${folder}: ${error.message}`);  // another user's, or still in use: no reason not to test
		}
	}
}

/** Which release this is and how old: one that was left over tests none of what changed since. */
function describe(folder) {
	const built = fs.statSync(path.join(folder, 'index.html')).mtime;
	const version = path.join(folder, 'VERSION');
	return `${folder} (VERSION ${fs.existsSync(version) ? fs.readFileSync(version, 'utf8').trim() : 'missing'}, `
		+ `built ${built.toISOString().slice(0, 16)}Z, ${((Date.now() - built) / 3600_000).toFixed(1)} h ago)`;
}

export default function setup() {
	if (!process.env.GODOT) throw new Error('GODOT is not set: the Godot 4.7.2 editor');
	// The servers run from this checkout. Not imported here: an import can rewrite its *.import files.
	if (!fs.existsSync(path.join(GAME, '.godot/global_script_class_cache.cfg'))) {
		throw new Error('the project is not imported yet; from the repository root: "$GODOT" --headless --path game --editor --quit');
	}
	sweep();
	let built = '';
	if (!process.env.UITERS_WEB_DIR) {
		console.log('UITERS_WEB_DIR is not set: building the release (deploy/build.sh)…');
		built = fs.mkdtempSync(path.join(os.tmpdir(), 'uiters-e2e-release-'));
		process.env.UITERS_WEB_DIR = buildWeb(built);
	}
	process.env.UITERS_WEB_DIR = path.resolve(process.env.UITERS_WEB_DIR);
	if (!fs.existsSync(path.join(process.env.UITERS_WEB_DIR, 'index.html'))) {
		throw new Error(`UITERS_WEB_DIR has no index.html: ${process.env.UITERS_WEB_DIR}`);
	}
	process.env.UITERS_E2E_RELEASE = describe(process.env.UITERS_WEB_DIR);  // for layer_reporter.mjs too
	console.log(`Testing the release ${process.env.UITERS_E2E_RELEASE}`);
	return () => {
		if (built) fs.rmSync(built, { recursive: true, force: true });
	};
}
