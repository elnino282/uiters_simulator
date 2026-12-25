// The release loads and starts in a browser, and says so when it cannot (docs/TESTING_STRATEGY.md, browser tests).
import { expect, LOST_SERVER, test, until } from '../support/fixtures.mjs';

test('the release boots to its first screen without an error', { tag: '@pr' }, async ({ world }) => {
	const player = await world.player('Boot');
	await player.open(world.site.url);
	const renderer = await player.page.evaluate(() => {
		const gl = document.createElement('canvas').getContext('webgl2');
		return gl && gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL);
	});
	expect(renderer, 'WebGL 2, drawn by the renderer every machine has').toContain('SwiftShader');
	expect(player.console.join('\n')).toContain('Godot Engine v4.7.2');
	await expect(player.page).toHaveTitle('UITERS');
	expect(player.sockets, 'the splash wakes the server up').toBeGreaterThan(0);
	// The splash is drawn: more than one colour on the canvas.
	const picture = await player.page.locator('#canvas').screenshot();
	const plain = await player.page.evaluate(async (data) => {
		const image = await createImageBitmap(await (await fetch(`data:image/png;base64,${data}`)).blob());
		const context = new OffscreenCanvas(image.width, image.height).getContext('2d');
		context.drawImage(image, 0, 0);
		return new Set(new Uint32Array(context.getImageData(0, 0, image.width, image.height).data.buffer)).size === 1;
	}, picture.toString('base64'));
	expect(plain, 'the canvas is one flat colour').toBe(false);
});

for (const kind of ['wasm', 'pck']) {
	test(`a failed download of the .${kind} shows the notice with its way back`, { tag: '@nightly' }, async ({ world }) => {
		const player = await world.player('Offline');
		world.allowed.page.push(/Failed to load resource|Failed to fetch|\[error\] (Error|TypeError)|Failed loading file/);
		await player.context.route(new RegExp(`/index\\.[^/]+\\.${kind}$`), (route) => route.abort('connectionreset'));
		await player.page.goto(world.site.url);
		await expect(player.page.locator('#outage')).toBeVisible();
		await expect(player.page.locator('#outage-reason')).toHaveText('Không tải được trò chơi.');
		await expect(player.page).toHaveTitle('Chưa thể vào trường · UITERS');
		// The notice looks for the site by itself and loads the page again once it is back.
		await player.context.unrouteAll();
		await player.booted();
	});
}

test.describe('without a server', () => {
	test.use({ serverUp: false });

	test('a player who comes while the server is down gets in with Thử lại', { tag: '@nightly' }, async ({ world }) => {
		const player = await world.player('Den Som');
		world.allowed.page.push(...LOST_SERVER);
		await player.open(world.site.url);
		await player.start();
		const tried = player.sockets;  // the game's first connection is among them, and failed
		await world.startServer();
		// Thử lại has the focus of the connection screen: Enter connects again.
		await player.pressUntil('Enter', () => player.sockets > tried, 'Thử lại to connect again');
		await until(() => player.loginOpen(), 'the login screen');
	});
});

test.describe('with a newer server', () => {
	test.use({ serverOptions: { args: ['--dev-login', '--newer-protocol'] } });

	test('an outdated page never logs in, and its button loads the page again', { tag: '@nightly' }, async ({ world }) => {
		const player = await world.player('Ban Cu');
		await player.open(world.site.url);
		await player.start();
		await player.page.evaluate(() => { window.e2eOldPage = true; });
		await player.pressUntil('Enter', () => player.page.evaluate(() => window.e2eOldPage !== true).catch(() => false), 'the page to load again');
		await player.booted();
		expect(world.server.events.filter((event) => event.event === 'joined'), 'the server let an outdated page in').toEqual([]);
		expect(await player.loginOpen()).toBe(false);
	});
});
