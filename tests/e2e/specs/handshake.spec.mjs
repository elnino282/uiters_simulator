// A page that stalls while it loads the campus, at the server's own handshake limit (every other test raises it, see
// PATIENT_HANDSHAKE_SECONDS in support/server.mjs).
import { expect, knownBug, test, until } from '../support/fixtures.mjs';

const STALL_MS = 5000;

/** Opens the game with a page that freezes as soon as its connection opens, as a slow phone does while it builds the
 * campus. Whether the login screen comes. */
async function loginAfterStall(world) {
	const player = await world.player('Khung Lai');
	await player.open(world.site.url);
	// The splash probes the server first; once that was answered the next connection is the game's.
	await until(() => player.received(''), 'the answer to the probe of the splash');
	await player.page.evaluate((stall) => {
		window.WebSocket = class extends WebSocket {
			constructor(...args) {
				super(...args);
				this.addEventListener('open', () => {
					const end = performance.now() + stall;
					while (performance.now() < end);
				}, { once: true });
			}
		};
	}, STALL_MS);
	await player.start();
	return until(() => player.loginOpen(), 'the login screen', STALL_MS + 20_000).catch(() => false);
}

test('a page that stalls while it loads the campus gets its login screen from a patient server', { tag: '@nightly' }, async ({ world }) => {
	expect(await loginAfterStall(world)).toBe(true);
});

test.describe('at the default handshake limit', () => {
	test.use({ serverOptions: { args: ['--dev-login'], handshake: null } });

	test('the same page gets its login screen', { tag: '@nightly' }, async ({ world }) => {
		knownBug('TB-30', await loginAfterStall(world), `the server drops a page that stalls for ${STALL_MS / 1000} s in the handshake (its limit is 3 s), and it never gets in by itself`);
	});
});
