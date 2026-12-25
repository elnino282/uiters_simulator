// Who gets in, and what is kept of it: accounts, Google's token and the remembered session, from the page to the database.
import crypto from 'node:crypto';
import { expect, test, until } from '../support/fixtures.mjs';

const PLAYERS = 'SELECT id, google_sub, name, avatar_json FROM players ORDER BY id';
const sha256 = (text) => crypto.createHash('sha256').update(text).digest('hex');

test('a new player logs in, makes a character and walks on the campus', { tag: '@pr' }, async ({ world }) => {
	const player = await world.player('An Moi');
	await player.toLogin(world.site.url);
	expect(world.server.rows(PLAYERS)).toEqual([]);
	await player.login();
	expect(world.server.rows(PLAYERS)).toMatchObject([{ google_sub: 'dev:an moi', name: 'An Moi', avatar_json: '' }]);
	const room = await player.enterRoom();
	expect(room.code).toBe('UIT');
	const [row] = world.server.rows(PLAYERS);
	expect(row.id).toBe(room.account);
	expect(Object.keys(JSON.parse(row.avatar_json)).length, 'the look of the character creator').toBeGreaterThan(3);
	const from = await player.standing();
	expect(from.level, 'a new player starts on the campus').toBe('');
	await player.walk('KeyD', (now) => now.x > from.x + 60, 'to walk to the right');
	await player.walk('KeyA', (now) => now.x < from.x + 30, 'to walk back');
	expect(Math.abs(player.server.member('An Moi').y - from.y), 'walked straight').toBeLessThan(2);
});

test.describe('Google', () => {
	// As the public server runs: no test login.
	test.use({ serverOptions: { args: [] } });

	test('a Google account gets in with the nonce the server gave', { tag: '@pr' }, async ({ world }) => {
		const player = await world.googlePlayer('Nguyen Van An', { sub: '1001' });
		await player.toLogin(world.site.url);
		await player.login();
		const room = await player.enterRoom();
		expect(room.code).toBe('UIT');
		const rows = world.server.rows(PLAYERS);
		expect(rows).toMatchObject([{ id: room.account, google_sub: 'google:1001' }]);
		expect(rows[0].avatar_json).not.toBe('');
		expect(world.google.asked, "times the server fetched Google's keys").toBe(1);
	});

	test('a token for another app, another login or another time is refused', { tag: '@pr' }, async ({ world }) => {
		const claims = { sub: '2002' };
		const player = await world.googlePlayer('Tran Binh', claims);
		await player.toLogin(world.site.url);
		const now = Math.floor(Date.now() / 1000);
		for (const [what, wrong] of [
			['audience', { aud: 'another-app.apps.googleusercontent.com' }],
			['nonce', { nonce: 'f'.repeat(64) }],
			['expiry', { iat: now - 7200, exp: now - 3600 }],
		]) {
			Object.assign(claims, wrong);
			const mark = player.mark();
			await player.page.click('#uiters-google button');
			// Google's button goes away while the server checks the token and comes back with its refusal.
			await until(() => player.frames.slice(mark).some((frame) => frame.sent && frame.data.length > 500), `the token with a wrong ${what} to be sent`);
			await until(() => player.loginOpen(), `the refusal of a wrong ${what}`);
			expect(world.server.rows(PLAYERS), `a wrong ${what} made an account`).toEqual([]);
			expect(world.server.members(), `a wrong ${what} got in`).toEqual([]);
			for (const claim of Object.keys(wrong)) delete claims[claim];
		}
		// The same page, account and key with every claim right: only those claims were in the way.
		await player.page.click('#uiters-google button');
		await until(() => world.server.rows(PLAYERS).length === 1, 'the right token to be taken');
	});
});

test('a reload goes back into the room with a new session token', { tag: '@pr' }, async ({ world }) => {
	const player = await world.player('Quay Lai');
	const room = await player.join(world.site.url);
	const first = await until(() => player.savedToken(), 'the browser to keep the session');
	const kept = () => world.server.rows('SELECT token_hash, player_id FROM sessions ORDER BY created_at, expires_at').map((row) => row.token_hash);
	expect(kept(), 'the database keeps the hash of the token, not the token').toEqual([sha256(first)]);

	const mark = world.server.mark();
	await player.page.reload();
	await player.booted();
	await player.start({ seen: true });
	const again = await world.server.waitFor('room', { after: mark, what: 'the player to be back' });
	expect(again).toMatchObject({ account: room.account, code: room.code });
	const second = await until(async () => {
		const token = await player.savedToken();
		return token !== first && token;
	}, 'the browser to keep the new token');
	expect(kept()).toContain(sha256(second));
	expect(world.server.rows(PLAYERS)).toHaveLength(1);
	// The old token has two minutes left, for a reconnect whose answer was lost, not its month.
	const [old] = world.server.rows('SELECT expires_at FROM sessions WHERE token_hash = ?', sha256(first));
	expect(old === undefined || old.expires_at < Date.now() / 1000 + 180, 'the old token is good for longer').toBe(true);
});

test('logging out ends the session on the server and in the browser', { tag: '@nightly' }, async ({ world }) => {
	world.seedAccount('Ra Ve');
	const player = await world.player('Ra Ve');
	await player.toLogin(world.site.url);
	await player.login();
	await until(() => player.savedToken(), 'the browser to keep the session');
	expect(world.server.rows('SELECT count(*) AS n FROM sessions')).toEqual([{ n: 1 }]);
	const mark = world.server.mark();
	await until(async () => {
		await player.click(577, 31);  // Đăng xuất on the room screen
		return world.server.events.slice(mark).some((event) => event.event === 'left');
	}, 'the logout');
	expect(world.server.rows('SELECT count(*) AS n FROM sessions')).toEqual([{ n: 0 }]);
	await until(async () => await player.savedToken() === '', 'the browser to forget the session');
	await player.page.reload();
	await player.booted();
	await player.start({ seen: true });
	await until(() => player.loginOpen(), 'the login screen');
});
