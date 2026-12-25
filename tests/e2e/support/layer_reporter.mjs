// Writes <folder>/e2e.json, the layer file tools/test_report.py merges with those of the other kinds of tests.
import fs from 'node:fs';
import path from 'node:path';

const STATUS = { expected: 'passed', unexpected: 'failed', flaky: 'flaky', skipped: 'skipped' };
// Playwright colours its messages.
const plain = (text) => text.replace(/\x1b\[[0-9;]*m/g, '');
const LOGS = 'e2e/logs';
const round = (milliseconds) => Math.round(milliseconds / 10) / 100;

export default class LayerReporter {
	#tests = [];
	#errors = [];
	#started = new Date();

	constructor({ folder }) {
		this.folder = folder;
	}

	onBegin(_config, suite) {
		this.#started = new Date();
		this.#tests = suite.allTests();
		// What an earlier run left must not pass for this one's if this one dies.
		fs.rmSync(path.join(this.folder, 'e2e.json'), { force: true });
		fs.rmSync(path.join(this.folder, LOGS), { recursive: true, force: true });
	}

	/** An error outside every test: the setup, or a file that does not load. */
	onError(error) {
		this.#errors.push(plain(error.stack ?? error.message ?? String(error.value)));
	}

	onEnd() {
		const checks = this.#tests.map((test) => this.#check(test));
		for (const error of this.#errors) checks.push(this.#entry('run', 'error', { note: error.split('\n')[0], log: this.#log('run', error) }));
		fs.mkdirSync(this.folder, { recursive: true });
		fs.writeFileSync(path.join(this.folder, 'e2e.json'), `${JSON.stringify({
			layer: 'e2e', started: this.#started.toISOString().replace(/\.\d+Z$/, 'Z'),
			seconds: Math.round((Date.now() - this.#started) / 100) / 10, seed: null,
			release: process.env.UITERS_E2E_RELEASE ?? '',  // setup.mjs
			checks,
		}, null, '\t')}\n`);
	}

	#entry(name, status, more = {}) {
		return { name, status, seconds: 0, note: '', log: '', checks: null, failures: null, known_bugs: [], metrics: {}, ...more };
	}

	#check(test) {
		const name = test.titlePath().filter(Boolean).join(' › ');
		// A test the run never reached (interrupted, or out of time) has no result: it did not pass, and Playwright calls it skipped.
		const reached = test.results.some((result) => result.status !== 'interrupted') || test.expectedStatus === 'skipped';
		if (!reached) return this.#entry(name, 'error', { note: 'the run ended before this test' });
		const output = test.results.flatMap((result) => result.stdout).map(String).join('');
		const failed = test.results.flatMap((result) => result.errors).map((error) => plain(error.stack ?? error.message ?? String(error.value)));
		return this.#entry(name, STATUS[test.outcome()], {
			seconds: round(test.results.reduce((sum, result) => sum + result.duration, 0)),
			note: failed.length > 0 ? failed[0].split('\n')[0] : test.annotations.find((one) => one.type === 'skip')?.description ?? '',
			log: failed.length > 0 ? this.#log(name, [...failed, ...this.#attached(test)].join('\n\n')) : '',
			known_bugs: [...new Set([...output.matchAll(/KNOWN BUG (TB-\d+):/g)].map((found) => found[1]))].sort(),
		});
	}

	#attached(test) {
		return test.results.flatMap((result) => result.attachments).filter((one) => one.contentType === 'text/plain')
			.map((one) => `--- ${one.name}\n${(one.body ?? fs.readFileSync(one.path)).toString()}`);
	}

	/** Writes `text` beside the other reports; its path from the folder of e2e.json. */
	#log(name, text) {
		const file = path.join(LOGS, `${name.replace(/[^\w]+/g, '-').slice(0, 100)}.log`);
		fs.mkdirSync(path.dirname(path.join(this.folder, file)), { recursive: true });
		fs.writeFileSync(path.join(this.folder, file), text);
		return file;
	}
}
