// The real game server as a process of its own (game/tests/support/probe_server.gd: the unchanged server scene, plus a
// JSON line per event), on a free port, with its database in a temporary folder.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { until } from './wait.mjs';

const GAME = path.resolve(import.meta.dirname, '../../../game');
export const CLIENT_ID = 'e2e.apps.googleusercontent.com';

// The server drops a page that has not finished the handshake within 3 s, and the page is busy loading the campus just
// then: with a software renderer on a shared machine that takes longer now and then (TB-30, which has its own test at
// the server's own limit). Every other test is about something else, so they give the page half a minute.
export const PATIENT_HANDSHAKE_SECONDS = 30;

// A worker that is killed cannot stop its server, which then ends by itself. It asks `kill -0`, which Windows lacks.
const PARENT = process.platform === 'win32' ? [] : [`--parent=${process.pid}`];

/** A port nobody uses now. */
export function freePort() {
	return new Promise((resolve, reject) => {
		const probe = net.createServer();
		probe.on('error', reject);
		probe.listen(0, '127.0.0.1', () => {
			const { port } = probe.address();
			probe.close(() => resolve(port));
		});
	});
}

export class GameServer {
	/** Events of every process this server ran as, oldest first: {event, …} as probe_server.gd says them. */
	events = [];
	log = '';
	/** How it ended when nobody asked it to ("exit 1", "exit SIGSEGV"), "" while that has not happened. */
	died = '';
	folder = fs.mkdtempSync(path.join(os.tmpdir(), 'uiters-e2e-server-'));
	port = 0;
	#process = null;

	/** `args`: more arguments for the server; `handshake`: its limit in seconds, null for its own; `env`: more variables. */
	constructor({ args = [], handshake = PATIENT_HANDSHAKE_SECONDS, env = {} } = {}) {
		this.args = [...args, `--google-client-id=${CLIENT_ID}`, ...(handshake === null ? [] : [`--auth-timeout=${handshake}`])];
		this.env = env;
	}

	get database() {
		return path.join(this.folder, 'accounts.db');
	}

	/** Starts it, or starts it again on the same database. */
	async start() {
		if (!process.env.GODOT) throw new Error('GODOT is not set: the Godot 4.7.2 editor (a release server takes no test login)');
		this.port = await freePort();
		const mark = this.mark();
		const child = spawn(process.env.GODOT, ['--headless', '--path', GAME, '--script', 'res://tests/support/probe_server.gd', '--',
			'--port', String(this.port), '--db', this.database, ...PARENT, ...this.args],
		// A home of its own: Godot writes user:// there.
		{ env: { ...process.env, HOME: this.folder, XDG_DATA_HOME: this.folder, XDG_CONFIG_HOME: this.folder, ...this.env } });
		this.#process = child;
		// stop() lets go of the process first, so an end that was asked for does not count.
		child.once('exit', (code, signal) => { if (this.#process === child) this.died = `exit ${code ?? signal}`; });
		let line = '';
		const read = (data) => {
			this.log += data;
			line += data;
			const lines = line.split('\n');
			line = lines.pop();
			for (const each of lines) {
				if (each.startsWith('PROBE ')) this.events.push(JSON.parse(each.slice(6)));
			}
		};
		child.stdout.setEncoding('utf8').on('data', read);
		child.stderr.setEncoding('utf8').on('data', (data) => { this.log += data; });
		await this.waitFor('started', { after: mark });
	}

	async stop() {
		const child = this.#process;
		this.#process = null;
		if (!child || child.exitCode !== null || child.signalCode !== null) return;
		const gone = new Promise((done) => child.once('close', done));  // with the last of its log
		child.kill('SIGTERM');
		const force = setTimeout(() => child.kill('SIGKILL'), 5000);
		await gone;
		clearTimeout(force);
	}

	/** Stops it and deletes its folder. */
	async discard() {
		await this.stop();
		fs.rmSync(this.folder, { recursive: true, force: true });
	}

	/** Now, for waitFor's `after`. */
	mark() {
		return this.events.length;
	}

	/** The first event `name` after `after` that `fits`. */
	waitFor(name, { after = 0, fits = () => true, what = name } = {}) {
		return until(() => {
			const found = this.events.slice(after).find((event) => event.event === name && fits(event));
			if (!found) this.#alive(what);
			return found;
		}, `the server's event: ${what}`);
	}

	/** No wait for a server that is gone: it would end as a timeout that says nothing of the crash. */
	#alive(what) {
		if (this.died) throw new Error(`the server stopped by itself (${this.died}) before: ${what}\n${this.log.slice(-2000)}`);
	}

	/** Who is logged in now: [{peer, account, name, room, level, x, y}]. */
	members() {
		this.#alive('who is logged in');
		return this.events.findLast((event) => event.event === 'state')?.members ?? [];
	}

	member(name) {
		return this.members().find((one) => one.name === name);
	}

	/** The rows of `query`, read while the server runs. */
	rows(query, ...values) {
		const database = new DatabaseSync(this.database, { readOnly: true });
		try {
			database.exec('PRAGMA busy_timeout = 5000');
			return database.prepare(query).all(...values);
		} finally {
			database.close();
		}
	}

	/** Changes the database before the player it is about logs in: a test's starting point. */
	seed(query, ...values) {
		const database = new DatabaseSync(this.database);
		try {
			database.exec('PRAGMA busy_timeout = 5000');
			database.prepare(query).run(...values);
		} finally {
			database.close();
		}
	}

	/** The error lines of its log that `allowed` does not explain; Godot's report of a crash is one. */
	errors(allowed = []) {
		return this.log.split('\n').filter((line) => /^(SCRIPT |USER |SHADER )?ERROR:|crashed with signal/.test(line) && !allowed.some((one) => one.test(line)));
	}
}
