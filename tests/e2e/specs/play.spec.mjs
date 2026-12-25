// Playing in the browser: a quest step and a round of a minigame are saved by the server.
import { expect, test, until } from '../support/fixtures.mjs';

const ORIENTATION = 'quest_orientation_day';
// A student who has done the first day and has been to the basketball court: Đi nhanh on the map then leads there.
const STUDENT = {
	items: ['item_student_card'], flags: ['map_unlocked', 'letter_processed'], quest_status: { [ORIENTATION]: 2 },
	quest_step: { [ORIENTATION]: 4 }, visited: ['loc_basketball_court_1'],
};

const SHOOTOUT = 'basketball_shootout';

/** The JSON object with `key` in a frame since `after`, from the player (`sent`) or from the server; null for none. */
function summary(player, key, sent, after) {
	for (const frame of player.frames.slice(after)) {
		const text = frame.data.toString('utf8');
		if (frame.sent === sent && text.includes(`"${key}":`)) return JSON.parse(text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1));
	}
	return null;
}

test('the first quest step at the gate is saved', { tag: '@nightly' }, async ({ world }) => {
	const player = await world.player('Tan Binh');
	const { account } = await player.join(world.site.url);
	const progress = () => JSON.parse(world.server.rows('SELECT progress_json FROM players WHERE id = ?', account)[0].progress_json || '{}');
	expect(progress().quest_step?.[ORIENTATION] ?? 0).toBe(0);
	await player.walk('KeyW', (now) => now.y < 45, 'to walk up to the guard');
	// E opens the talk with the guard and then goes on to its next line.
	await player.pressUntil('KeyE', () => progress().quest_step?.[ORIENTATION] >= 1, 'the quest step in the database', { every: 1200 });
	expect(progress().flags).toContain('map_unlocked');
});

test('a round of Ném bóng is played and its score saved', { tag: '@pr' }, async ({ world }) => {
	test.setTimeout(900_000);
	world.seedAccount('Nem Bong', STUDENT);
	const player = await world.player('Nem Bong');
	await player.toLogin(world.site.url);
	await player.login();
	const { account } = await player.enterRoom();
	await player.standing();
	const scores = () => world.server.rows('SELECT player_id, score, detail_json FROM scores WHERE game = ?', SHOOTOUT);
	const asked = () => player.frames.filter((frame) => frame.sent && frame.data.includes(SHOOTOUT)).length;

	// Đi nhanh, from the gate to the court: the server moves the player there itself.
	await until(async () => {
		await player.press('KeyM');
		await player.page.waitForTimeout(500);  // the menu opens
		await player.click(470, 183);  // Bóng rổ
		return until(() => player.server.member('Nem Bong')?.y < -1700, 'the court', 4000).catch(() => null);
	}, 'Đi nhanh to lead to the court');

	// The court's menu asks for its leaderboard, and Ném bóng, which has the focus, then opens a round on the server.
	await player.pressUntil('KeyE', () => asked() >= 1, 'the menu of the court');
	await player.pressUntil('Enter', () => asked() >= 2, 'the round to open');
	expect(scores()).toEqual([]);
	const mark = player.mark();
	// The swipes that reach the rim from the round's first four places: a throw that goes in leads to the next one. Each is
	// held until the ball of the throw before is back in the hand.
	for (const [x, y] of [[0, -59], [28, -64], [-28, -64], [0, -90]]) await player.drag([320, 291], [320 + x, 291 + y], 2500);
	// Its minute is the game's: a page that draws a few frames a second needs several of ours for it. Seen on a busy
	// machine: six. So this limit only ends a round that is stuck.
	const sent = await until(() => summary(player, 'throws', true, mark), "the round to end after the game's minute", 600_000);
	const told = await until(() => summary(player, 'saved', false, mark), 'the answer of the server');
	expect(sent.makes, 'a throw went in').toBeGreaterThan(0);
	expect(told).toMatchObject({ game: SHOOTOUT, saved: true, score: sent.points });
	const rows = scores();
	expect(rows).toHaveLength(1);
	expect(rows[0]).toMatchObject({ player_id: account, score: sent.points });
	expect(JSON.parse(rows[0].detail_json)).toMatchObject({ attempts: 4, makes: sent.makes });
});
