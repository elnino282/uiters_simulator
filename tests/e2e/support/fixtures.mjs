// What every browser test starts from: its own server and database, the release behind a local site, and players. After
// the test nothing may have gone wrong unseen: a page error, a request to another host, a missing file or an error in the
// server's log fails it, and so does a server that ended by itself.
import { test as base, expect } from '@playwright/test';
import { FakeGoogle } from './google.mjs';
import { LOST_SERVER, Player } from './player.mjs';
import { freePort, GameServer } from './server.mjs';
import { Site } from './site.mjs';
import { until } from './wait.mjs';

export { expect, freePort, LOST_SERVER, Site, until };

class World {
	players = [];
	/** Patterns this test explains: console lines of a page, error lines of the server. */
	allowed = { page: [], server: [] };

	constructor(browser) {
		this.browser = browser;
	}

	/** A player with a browser of its own (Player.create's `options`; the test's `use` options apply too). */
	async player(name, options = {}) {
		const player = await Player.create(this.browser, this.server, name, options);
		this.players.push(player);
		return player;
	}

	/** A player with a Google account (its number is `sub`), whose token has `claims`: the test may change them later. */
	googlePlayer(name, claims, options = {}) {
		return this.player(name, { ...options, credential: (clientId, nonce) => this.google.token({ aud: clientId, nonce, name, email: 'player@example.com', ...claims }) });
	}

	/** An account that has its look already (so its login opens the room screen), with `progress` (GameState). */
	seedAccount(name, progress = {}) {
		this.server.seed('INSERT INTO players (google_sub, name, major, avatar_json, created_at, progress_json) VALUES (?, ?, ?, ?, ?, ?)',
			`dev:${name.toLowerCase()}`, name, '', '{}', '2026-01-01T00:00:00', JSON.stringify(progress));
	}

	/** Starts the server again on the same database and the site leads to it. */
	async startServer() {
		await this.server.start();
		this.restoreLinks();
	}

	async stopServer() {
		this.site.gamePort = 0;
		await this.server.stop();
	}

	/** An outage with the server still running: cuts every game connection, and the site leads to no server until
	 * restoreLinks(). How many it cut. (site.drop() alone cuts them and lets the pages connect again at once.) */
	cutLinks() {
		this.site.gamePort = 0;
		return this.site.drop();
	}

	restoreLinks() {
		this.site.gamePort = this.server.port;
	}
}

export const test = base.extend({
	/** Arguments and options of this test's server (GameServer), and whether it runs when the test begins. */
	serverOptions: [{ args: ['--dev-login'] }, { option: true }],
	serverUp: [true, { option: true }],

	google: async ({}, use) => {
		const google = new FakeGoogle();
		await google.listen();
		await use(google);
		await google.close();
	},

	world: async ({ browser, google, serverOptions, serverUp }, use, testInfo) => {
		const world = new World(browser);
		world.google = google;
		world.server = new GameServer({ ...serverOptions, args: [...serverOptions.args, `--certs-url=${google.certsUrl}`] });
		world.site = new Site(process.env.UITERS_WEB_DIR);
		await world.site.listen();
		try {
			if (serverUp) await world.startServer();
			await use(world);
			for (const player of world.players) {
				expect.soft(player.unexplained(world.allowed.page), `${player.name}'s page went wrong`).toEqual([]);
			}
			expect.soft(world.site.missing, 'files the release lacks').toEqual([]);
			// Stopped before the look at its log: a server that is just crashing has then said so.
			await world.stopServer();
			expect.soft(world.server.died, 'the server ended by itself').toBe('');
			expect.soft(world.server.errors(world.allowed.server), "errors in the server's log").toEqual([]);
		} finally {
			if (testInfo.status !== testInfo.expectedStatus || testInfo.errors.length > 0) {
				for (const player of world.players) {
					await testInfo.attach(`console-${player.name}`, { body: player.console.join('\n'), contentType: 'text/plain' });
				}
				await testInfo.attach('server-log', { body: world.server.log, contentType: 'text/plain' });
			}
			for (const player of world.players) await player.context.close().catch(() => {});
			await world.site.close();
			await world.server.discard();
		}
	},
});

/** A bug of the game that is not fixed yet (tests/known_bugs.json): `holds` is what should be true. While it is not, the
 * test says so and stays green; once it is, the test fails, so that the fix turns this into an expect(). */
export function knownBug(id, holds, message) {
	if (holds) throw new Error(`${id} looks fixed (${message}): use expect() here and remove it from tests/known_bugs.json`);
	console.log(`KNOWN BUG ${id}: ${message}`);
}
