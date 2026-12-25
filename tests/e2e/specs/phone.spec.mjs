// A phone: touch only, landscape, and the card that asks to turn it.
import { expect, test, until } from '../support/fixtures.mjs';

test.use({
	hasTouch: true,
	isMobile: true,
	userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36',
});

test.describe('in landscape', () => {
	// One pixel of the game is one of the page's: its corners are where the HUD's are.
	test.use({ viewport: { width: 844, height: 390 }, deviceScaleFactor: 2 });

	test('a player gets from the first touch into the room and walks with the stick', { tag: '@nightly' }, async ({ world }) => {
		const player = await world.googlePlayer('Cam Ung', { sub: '3003' });
		await player.open(world.site.url);
		await expect(player.page.locator('#uiters-rotate')).toBeHidden();
		await until(async () => {
			await player.tap(320, 180);
			return until(() => player.loginOpen(), 'the login screen', 5000).catch(() => null);
		}, 'the login screen');
		await player.page.tap('#uiters-google button');
		const mark = world.server.mark();
		await until(async () => {
			await player.tap(535, 318);  // Tiếp tục of the character creator
			return until(() => world.server.events.slice(mark).some((event) => event.event === 'room'), 'the room', 8000).catch(() => null);
		}, 'the player to be in a room');
		const from = await player.standing();

		const finger = await player.context.newCDPSession(player.page);
		const touch = (type, ...touchPoints) => finger.send('Input.dispatchTouchEvent', { type, touchPoints });
		await touch('touchStart', { x: 52, y: 338, id: 0 });  // the middle of the stick
		await touch('touchMove', { x: 82, y: 338, id: 0 });
		await until(() => player.server.member('Cam Ung')?.x > from.x + 60, 'the stick to walk the player to the right');
		await touch('touchEnd');
		// Letting go stops: no two answers of the server differ any more.
		await until(async () => {
			const { x } = await player.standing();
			await player.page.waitForTimeout(1000);
			return player.server.member('Cam Ung')?.x === x;
		}, 'the player to stand still');
	});
});

test.describe('in portrait', () => {
	test.use({ viewport: { width: 390, height: 844 } });

	test('the page asks to turn the phone and lets go when it is turned', { tag: '@nightly' }, async ({ world }) => {
		const player = await world.player('Cam Doc');
		await player.open(world.site.url);
		const card = player.page.locator('#uiters-rotate');
		await expect(card).toBeVisible();
		await expect(card.locator('h2')).toHaveText('Xoay ngang điện thoại');
		// It covers the whole page, so that nothing behind it can be pressed.
		expect(await card.boundingBox()).toEqual({ x: 0, y: 0, width: 390, height: 844 });
		await player.page.setViewportSize({ width: 844, height: 390 });
		await expect(card).toBeHidden();
	});
});
