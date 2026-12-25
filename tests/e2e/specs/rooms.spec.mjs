// Players together: what one does reaches the other's browser, and both find their way back after a break.
import { expect, LOST_SERVER, test, until } from '../support/fixtures.mjs';

// Two pages at once: at the game's own size each has a quarter of the pixels to draw, and the other specs keep the big one.
test.use({ viewport: { width: 640, height: 360 } });

/** Waits until both are back in the shared room, after `mark`. */
async function bothBack(world, mark, [an, binh], accounts) {
	const back = () => world.server.events.slice(mark).filter((event) => event.event === 'room');
	await until(() => accounts.every((account) => back().some((event) => event.account === account)), 'both players to be back');
	expect(back().map((event) => event.code), 'the room they were in').toEqual(back().map(() => 'UIT'));
	await an.standing();
	await binh.standing();
	expect(world.server.members().map((one) => one.account).sort(), 'one figure per account').toEqual([...accounts].sort());
}

test('two players see each other walk, chat and leave', { tag: '@pr' }, async ({ world }) => {
	test.setTimeout(480_000);
	const an = await world.player('An Mot');
	const binh = await world.player('Binh Hai');
	await an.join(world.site.url);
	await binh.join(world.site.url);
	await until(() => an.received('Binh Hai'), "Binh to reach An's browser");
	await until(() => binh.received('An Mot'), "An to reach Binh's browser");

	const from = await an.standing();
	const walked = binh.mark();
	await an.walk('KeyA', (now) => now.x < from.x - 60, 'to walk to the left');
	await until(() => {
		const now = an.server.member('An Mot');
		return now && binh.receivedPosition(now.x, now.y, walked);
	}, "An's new place to reach Binh's browser");

	const said = binh.mark();
	// Said again until it arrives: a page that stands still for 15 s connects again (NetClient.SILENCE_SECONDS), and what is
	// said meanwhile is lost.
	await until(async () => {
		await an.press('Enter');
		await an.type('chao Binh nhe');
		await an.press('Enter');
		return until(() => binh.received('chao Binh nhe', said), 'the line', 15_000).catch(() => null);
	}, "An's line to reach Binh's browser", 150_000);
	await until(() => an.received('chao Binh nhe', 0, true), 'the line An sent');

	// Said once as well, so when An connected again just then, Binh comes back and leaves again. Only then: a server that forgot
	// to tell An fails here.
	let leaving = binh;
	await until(async () => {
		const { peer } = await an.standing();
		const alone = an.mark();
		const mark = world.server.mark();
		await leaving.context.close();
		try {
			return await until(() => an.received('Binh Hai đã rời phòng', alone), 'An to be told that Binh left');
		} catch (error) {
			if (!world.server.events.slice(mark).some((event) => event.event === 'left' && event.peer === peer)) throw error;
		}
		leaving = await world.player('Binh Hai');
		await leaving.join(world.site.url);
		return false;
	}, 'An to be told that Binh left', 150_000);
	await until(() => world.server.members().every((one) => one.name === 'An Mot'), 'the room to hold An alone');
});

test.describe('with Google accounts', () => {
	// A player of the public server connects again with the session token, which a restarted server only has in its database.
	test.use({ serverOptions: { args: [] } });

	test('both players come back by themselves after a cut and after a server restart', { tag: '@pr' }, async ({ world }) => {
		const players = [await world.googlePlayer('An Mot', { sub: '1' }), await world.googlePlayer('Binh Hai', { sub: '2' })];
		for (const player of players) await player.join(world.site.url);
		const rows = () => world.server.rows('SELECT id, google_sub, avatar_json, created_at FROM players ORDER BY id');
		const accounts = rows();
		expect(accounts).toHaveLength(2);
		world.allowed.page.push(...LOST_SERVER);
		// Two players dropped at once: the server still sends each the other's leaving.
		world.allowed.server.push(/Condition "ready_state != STATE_OPEN" is true/);

		let mark = world.server.mark();
		expect(world.site.drop()).toBe(2);
		await bothBack(world, mark, players, accounts.map((one) => one.id));

		await world.stopServer();
		mark = world.server.mark();
		await world.startServer();
		await bothBack(world, mark, players, accounts.map((one) => one.id));
		expect(rows(), 'the accounts they had').toEqual(accounts);
		expect(world.google.asked, 'nobody needed Google again').toBe(1);
	});
});

test('a player comes back by itself from an outage that outlasts its first attempts', { tag: '@nightly' }, async ({ world }) => {
	const player = await world.player('Mat Mang');
	const room = await player.join(world.site.url);
	await until(() => player.savedToken(), 'the browser to keep the session');
	world.allowed.page.push(...LOST_SERVER);
	const mark = world.server.mark();
	const sockets = player.sockets;
	expect(world.cutLinks()).toBe(1);
	await world.server.waitFor('left', { after: mark, fits: (event) => event.peer === room.peer, what: 'the player to be out' });
	await until(() => player.sockets >= sockets + 2, 'two attempts to connect again');
	expect(world.server.members(), 'nobody gets in while the links are cut').toEqual([]);
	world.restoreLinks();
	const again = await world.server.waitFor('room', { after: mark, what: 'the player to be back' });
	expect(again).toMatchObject({ account: room.account, code: room.code });
});

test('a friend gets into a private room by its link and by its code', { tag: '@nightly' }, async ({ world }) => {
	for (const name of ['Chu Phong', 'Ban Link', 'Ban Ma']) world.seedAccount(name);
	/** `player` at the room screen, which an account with a look gets after its login. */
	const atRooms = async (name, url = world.site.url) => {
		const player = await world.player(name);
		await player.toLogin(url);
		await player.login();
		return player;
	};
	const roomOf = (name) => world.server.member(name)?.room;

	const host = await atRooms('Chu Phong');
	const code = await until(async () => {
		await host.click(518, 190);  // Tạo mã phòng
		return until(() => roomOf('Chu Phong'), 'the private room', 5000).catch(() => null);
	}, 'the private room');
	expect(code).toMatch(/^[A-HJ-NP-Z2-9]{6}$/);

	const linked = await atRooms('Ban Link', `${world.site.url}#room=${code}`);
	await until(() => roomOf('Ban Link'), 'the friend with the link to be in a room');
	expect(roomOf('Ban Link')).toBe(code);
	expect(await linked.page.evaluate(() => location.hash), 'a reload would join the room again').toBe('');
	await linked.context.close();

	const typed = await atRooms('Ban Ma');
	await until(async () => {
		await typed.click(318, 133);  // the code field
		await typed.page.keyboard.press('ControlOrMeta+A');
		await typed.type(code);
		await typed.click(318, 190);  // Vào phòng bạn
		return until(() => roomOf('Ban Ma'), 'the room of the code', 5000).catch(() => null);
	}, 'the friend with the code to be in a room');
	expect(roomOf('Ban Ma')).toBe(code);
	expect(world.server.members().map((one) => one.name).sort()).toEqual(['Ban Ma', 'Chu Phong']);
});

test('a second tab takes the account over and the first one stays out', { tag: '@nightly' }, async ({ world }) => {
	const player = await world.player('Hai Tab');
	const room = await player.join(world.site.url);
	await until(() => player.savedToken(), 'the browser to keep the session');
	const mark = world.server.mark();
	const tab = await player.newPage();
	await player.open(world.site.url, tab);
	await player.start({ seen: true, page: tab });
	const again = await world.server.waitFor('room', { after: mark, what: 'the second tab to be in the room' });
	expect(again.account).toBe(room.account);
	expect(again.peer).not.toBe(room.peer);
	await world.server.waitFor('left', { after: mark, fits: (event) => event.peer === room.peer, what: 'the first tab to be out' });
	// The first tab must not fight for the account: longer than its first attempts to connect again would take (1 + 2 s).
	const sockets = player.sockets;
	await player.page.waitForTimeout(5000);
	expect(player.sockets, 'the first tab connected again by itself').toBe(sockets);
	expect(world.server.members().map((one) => one.peer)).toEqual([again.peer]);
});
