// The browser tests: the release build ("Web Hosted", deploy/build.sh) in headless Chromium against real server processes.
//   cd tests/e2e && npm ci && npx playwright install chromium --only-shell
//   "$GODOT" --headless --path ../../game --editor --quit     once per checkout: the servers run from it
//   GODOT=<Godot 4.7.2 editor> npx playwright test            every test; --grep @pr or --grep @nightly for a part
// UITERS_WEB_DIR: the release's folder with index.html (else build.mjs makes one). UITERS_REPORT_DIR: where the reports
// go, <repository>/test-results without it: e2e.json for tools/test_report.py, the rest in its folder e2e/.
import path from 'node:path';
import { defineConfig } from '@playwright/test';

const CI = Boolean(process.env.CI);
const REPORTS = path.resolve(process.env.UITERS_REPORT_DIR || path.join(import.meta.dirname, '../../test-results'));

export default defineConfig({
	testDir: './specs',
	globalSetup: './support/setup.mjs',
	outputDir: path.join(REPORTS, 'e2e/artifacts'),
	// One at a time: every page draws with the processor, and two starve each other.
	workers: 1,
	forbidOnly: CI,
	// The retry tells a flaky test from a broken one; a flaky test still fails the run.
	retries: CI ? 1 : 0,
	failOnFlakyTests: true,
	timeout: 240_000,
	// A run that hangs ends by itself, so that its report is still written: a CI job needs a longer limit than this.
	// The longest wait, a stuck round of play.spec.mjs, fits in twice (11 minutes each, with its retry).
	globalTimeout: CI ? 40 * 60_000 : 0,
	reporter: [
		['list'],
		['html', { open: 'never', outputFolder: path.join(REPORTS, 'e2e/html') }],
		['junit', { outputFile: path.join(REPORTS, 'e2e/junit.xml') }],
		['json', { outputFile: path.join(REPORTS, 'e2e/playwright.json') }],
		['./support/layer_reporter.mjs', { folder: REPORTS }],
	],
	use: {
		// Twice the game's 640x360: no bars around it, and whole pixels.
		viewport: { width: 1280, height: 720 },
		screenshot: 'only-on-failure',
		// Its film strip stands in for a video, which would cost the drawing more time.
		trace: { mode: 'retain-on-failure', screenshots: true, snapshots: false, sources: false },
		launchOptions: {
			args: [
				// The same software renderer on every machine, with or without a graphics card.
				'--use-angle=swiftshader', '--enable-unsafe-swiftshader',
				// No name but this machine's resolves, whatever asks (the pages' own requests are also checked, support/player.mjs).
				'--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1',
			],
		},
	},
});
