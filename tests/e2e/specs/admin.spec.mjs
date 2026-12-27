// The admin page (PD-125) in a browser, with the headers of its site in deploy/Caddyfile, against a real server.
import fs from 'node:fs';
import path from 'node:path';
import { expect, freePort, Site, test, until } from '../support/fixtures.mjs';

test('the owner logs in to the admin page and finds a player', { tag: '@nightly' }, async ({ world }) => {
	// The release's copy, beside web/: deploy/build.sh names each file of it, so one it forgets is missing here too.
	const page = path.join(process.env.UITERS_WEB_DIR, '../admin');
	if (!fs.existsSync(path.join(page, 'index.html'))) throw new Error(`the release has no admin page: ${page}`);
	const site = new Site(page, ':8081');
	await site.listen();
	try {
		site.adminPort = await freePort();
		// The server takes requests of this page only.
		world.server.args.push('--admin-port', String(site.adminPort), '--admin-dev');
		world.server.env.ADMIN_ORIGIN = site.url.slice(0, -1);
		await world.stopServer();
		await world.startServer();
		world.seedAccount('Nguoi Choi');
		world.seedAccount('Ban Hoc');

		const owner = await world.player('Owner');
		await owner.page.goto(site.url);
		await expect(owner.page.locator('#app')).toBeHidden();
		await owner.page.getByRole('button', { name: 'Vào thử ở máy' }).click();
		await expect(owner.page.locator('#app')).toBeVisible();
		await expect(owner.page.getByRole('heading', { name: 'Tổng quan' })).toBeVisible();

		await owner.page.getByRole('link', { name: 'Người chơi', exact: true }).click();
		const found = owner.page.locator('[data-scroll=players] a.item .title');
		await expect(found).toHaveCount(2);
		await owner.page.getByRole('searchbox').fill('nguoi');
		await expect(found).toHaveText(['Nguoi Choi']);
		await found.click();
		await expect(owner.page.locator('.pane')).toContainText('Nguoi Choi');
		expect(site.missing).toEqual([]);
	} finally {
		await site.close();
	}
});
