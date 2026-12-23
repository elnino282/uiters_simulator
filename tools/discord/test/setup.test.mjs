// setup.mjs against the in-memory guild: dry-run, apply, idempotency, conflicts, permissions, errors, secrets.
import assert from 'node:assert/strict';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';
import { run } from '../setup.mjs';
import { P, invitePermissions } from '../lib/permissions.mjs';
import { readOnly, DryRunWriteError } from '../lib/discord.mjs';
import { validateConfig } from '../lib/config.mjs';
import { BOT, FakeApiError, FakeDiscord, GUILD, TOKEN, WEBHOOK_TOKEN } from './fake_discord.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
// A fresh-server copy of config.json: the real one pins IDs of the live UITERS server, which the fake does not have.
const CONFIG = JSON.parse(readFileSync(join(HERE, 'fixtures', 'config.fresh.json'), 'utf8'));
const AVATAR = join(HERE, '..', '..', '..', CONFIG.branding.avatar_source);
// Saturday 2026-12-12 00:00 in Asia/Ho_Chi_Minh is 2026-12-11T17:00Z; "now" is a Thursday afternoon there.
const NOW = Date.parse('2026-12-10T08:00:00Z');

function sandbox() {
	const root = mkdtempSync(join(tmpdir(), 'uiters-discord-'));
	const avatar = join(root, CONFIG.branding.avatar_source);
	mkdirSync(dirname(avatar), { recursive: true });
	copyFileSync(AVATAR, avatar);
	return root;
}

/** Runs setup.mjs with the fake; returns { code, out, lines }. */
async function setup(fake, argv = [], { root = sandbox(), config = CONFIG } = {}) {
	const lines = [];
	const args = [...argv];
	const path = join(root, 'config.json');
	writeFileSync(path, JSON.stringify(config));
	args.push('--config', path);
	const code = await run(args, {
		client: fake,
		env: { DISCORD_BOT_TOKEN: TOKEN, DISCORD_GUILD_ID: GUILD },
		now: NOW,
		write: (line) => lines.push(line),
		repo: root,
		dirs: { state: join(root, 'state'), snapshots: join(root, 'snapshots'), reports: join(root, 'reports') },
	});
	return { code, out: lines.join('\n'), lines, root };
}

const level = (result, name) => result.lines.filter((line) => line.startsWith(name));
const allChannels = () => CONFIG.categories.flatMap((category) => category.channels);
const verifiedRoles = CONFIG.roles.filter((role) => role.verified !== false);

describe('dry-run', () => {
	it('reads only, plans every missing item and exits 0', async () => {
		const fake = new FakeDiscord();
		const result = await setup(fake);
		assert.equal(fake.writes().length, 0, 'a dry-run sent a write');
		assert.equal(result.code, 2, 'server settings are proposals for an admin');
		assert.equal(level(result, 'ERROR').length + level(result, 'CONFLICT').length, 0, result.out);
		assert.equal(level(result, 'CREATE   role').length, verifiedRoles.length);
		assert.equal(level(result, 'CREATE   category').length, CONFIG.categories.length);
		assert.match(result.out, /CREATE {3}forum #báo-lỗi in Support/);
		assert.match(result.out, /WARNING  role K21 \(2026\) is not verified/);
		assert.match(result.out, /dry-run: nothing was changed/);
		assert.ok(!existsSync(join(result.root, 'snapshots')), 'a dry-run wrote a snapshot');
	});

	it('cannot write even if the planner asked: the client is read-only', async () => {
		const client = readOnly(new FakeDiscord());
		await assert.rejects(client.post('/guilds/1/roles', {}), DryRunWriteError);
		await assert.rejects(client.put('/guilds/1/onboarding', {}), DryRunWriteError);
		await assert.rejects(client.patch('/guilds/1/members/@me', {}), DryRunWriteError);
		await assert.rejects(client.delete('/channels/1'), DryRunWriteError);
	});
});

describe('apply', () => {
	it('creates everything missing, then a second run changes nothing', async () => {
		const fake = new FakeDiscord();
		const root = sandbox();
		const first = await setup(fake, ['--apply', '--apply-branding'], { root });
		assert.equal(level(first, 'ERROR').length, 0, first.out);
		assert.equal(fake.roles.length - 2, verifiedRoles.length);
		assert.equal(fake.channels.length, CONFIG.categories.length + allChannels().length);
		for (const role of fake.roles.slice(2)) assert.equal(role.permissions, '0', `${role.name} got permissions`);
		assert.equal(fake.automod.length, 3, 'three AutoMod rules (the preset rule is off)');
		for (const rule of fake.automod) {
			assert.ok(rule.actions.every((action) => [1, 2].includes(action.type)), 'only block and alert actions');
			assert.equal(rule.enabled, true);
		}
		assert.equal(fake.onboarding.enabled, false, 'onboarding must be written switched off');
		assert.equal(fake.onboarding.prompts.length, 4);
		assert.equal(fake.webhooks.length, 1);
		assert.equal(fake.messages.length, 3, 'welcome, rules and guide');
		assert.ok(fake.messages.every((message) => message.allowed_mentions.parse.length === 0));
		// {#ch_rules} became a clickable mention of the channel created in this same run.
		const rules = fake.channels.find((channel) => channel.name === 'nội-quy');
		const welcome = fake.messages.find((message) => message.embeds[0].title.startsWith('Chào mừng'));
		assert.ok(welcome.embeds[0].description.includes(`<#${rules.id}>`), welcome.embeds[0].description);
		assert.ok(fake.messages.every((message) => !message.embeds[0].description.includes('{#')));
		assert.equal(fake.member.nick, 'Đậu Đậu');
		assert.equal(fake.events.length, 0, 'events are not approved');

		// Every new channel inside Administration denies @everyone View Channel and lets the bot in.
		const admin = fake.channels.find((c) => c.type === 4 && c.name === 'Administration');
		for (const channel of fake.channels.filter((c) => c.parent_id === admin.id)) {
			const everyone = channel.permission_overwrites.find((o) => o.id === GUILD);
			assert.ok((BigInt(everyone.deny) & P.VIEW_CHANNEL) === P.VIEW_CHANNEL, `${channel.name} is visible`);
			assert.ok(channel.permission_overwrites.some((o) => o.id === BOT && o.type === 1));
		}

		const writes = fake.writes().length;
		const second = await setup(fake, ['--apply', '--apply-branding'], { root });
		assert.equal(fake.writes().length, writes, `second run wrote:\n${second.out}`);
		assert.equal(level(second, 'CREATE').length, 0, second.out);
		assert.equal(level(second, 'CONFLICT').length, 0, second.out);
	});

	it('is idempotent without the state file too (matching by name, type and category)', async () => {
		const fake = new FakeDiscord();
		await setup(fake, ['--apply']);
		const writes = fake.writes().length;
		const fresh = await setup(fake, ['--apply']); // new sandbox: no state file
		assert.equal(fake.writes().length, writes, fresh.out);
		// The bot's own message is recognised by its title, so nothing is posted twice.
		assert.match(fresh.out, /SKIP {5}message "Chào mừng bạn đến với UITERS! 🐼" in #chào-mừng: up to date/);
	});

	it('stops at the first API error and resumes without duplicates', async () => {
		const error = new FakeApiError(500, 0, 'Internal Server Error');
		const fake = new FakeDiscord({ failures: [{ method: 'post', match: /\/channels$/, error, times: 0 }] });
		const root = sandbox();
		// Fail the 4th channel create.
		let creates = 0;
		const post = fake.post.bind(fake);
		fake.post = async (route, options) => {
			if (route.endsWith('/channels') && ++creates === 4) throw error;
			return post(route, options);
		};
		const first = await setup(fake, ['--apply'], { root });
		assert.equal(first.code, 1);
		assert.match(first.out, /ERROR {4}.*HTTP 500.*unknown result.*stopped here.*run the dry-run first/);
		const saved = JSON.parse(readFileSync(join(root, 'state', `${GUILD}.json`), 'utf8'));
		assert.equal(saved.created.length, verifiedRoles.length + 3);

		const second = await setup(fake, ['--apply'], { root });
		assert.equal(level(second, 'ERROR').length, 0, second.out);
		const names = fake.channels.map((c) => `${c.type}:${c.name}`);
		assert.equal(new Set(names).size, names.length, 'a channel was created twice');
		assert.equal(fake.channels.length, CONFIG.categories.length + allChannels().length);
	});
});

describe('existing server', () => {
	it('reports conflicts and creates nothing for them', async () => {
		const fake = new FakeDiscord({
			channels: [
				{ id: '300000000000000001', type: 4, name: 'Support', permission_overwrites: [] },
				{ id: '300000000000000002', type: 0, name: 'báo-lỗi', parent_id: '300000000000000001', permission_overwrites: [] },
				{ id: '300000000000000003', type: 0, name: 'bida', parent_id: null, permission_overwrites: [] },
			],
			roles: [
				{ id: '300000000000000010', name: 'Tester', position: 2, permissions: '0', managed: false },
				{ id: '300000000000000011', name: 'tester', position: 3, permissions: '0', managed: false },
			],
		});
		const result = await setup(fake, ['--apply']);
		assert.equal(result.code, 2, result.out);
		assert.match(result.out, /CONFLICT forum #báo-lỗi: #báo-lỗi \(text\) exists with another type/);
		assert.match(result.out, /CONFLICT text #bida: #bida exists under no category/);
		assert.match(result.out, /CONFLICT role Tester: 2 items have this name/);
		assert.equal(fake.channels.filter((c) => c.name === 'bida').length, 1);
		assert.equal(fake.channels.filter((c) => c.name === 'báo-lỗi').length, 1);
		assert.equal(fake.roles.filter((r) => r.name.toLowerCase() === 'tester').length, 2);
		assert.match(result.out, /SKIP {5}category Support exists/);
		// The playtest channel only needed the Tester role in its overwrites: blocked, not created without it.
		assert.ok(!fake.channels.some((c) => c.name === 'playtest'));
	});

	it('proposes missing forum tags instead of editing the forum', async () => {
		const fake = new FakeDiscord({
			channels: [
				{ id: '300000000000000001', type: 4, name: 'Support', permission_overwrites: [] },
				{ id: '300000000000000002', type: 15, name: 'góp-ý', parent_id: '300000000000000001', permission_overwrites: [], available_tags: [{ id: '1', name: 'Bida' }] },
			],
		});
		const result = await setup(fake, ['--apply']);
		assert.match(result.out, /PROPOSE {2}forum #góp-ý: add tags Bóng bàn, Cầu lông/);
		assert.ok(!fake.calls.some((call) => call.method === 'patch'), 'the forum was edited');
		assert.equal(fake.channels.find((c) => c.name === 'góp-ý').available_tags.length, 1);
	});

	it('leaves existing onboarding and AutoMod rules alone', async () => {
		const fake = new FakeDiscord({
			onboarding: { guild_id: GUILD, prompts: [{ id: '1', title: 'Old', options: [] }], default_channel_ids: [], enabled: true, mode: 0 },
			automod: [{ id: '400000000000000001', name: 'Old spam rule', trigger_type: 3, actions: [], enabled: true }],
		});
		const result = await setup(fake, ['--apply']);
		assert.ok(!fake.calls.some((call) => call.method === 'put'), 'onboarding was overwritten');
		assert.match(result.out, /SKIP {5}onboarding is already set up/);
		assert.match(result.out, /SKIP {5}automod "UITERS · Spam": Discord allows 1 spam rule and "Old spam rule" is it/);
		assert.match(result.out, /PROPOSE {2}automod "UITERS · Spam": does not block the message/);
		assert.equal(fake.automod.filter((r) => r.trigger_type === 3).length, 1);
		assert.ok(existsSync(join(result.root, 'reports', 'onboarding-proposal.json')));
	});

	it('does not create a private channel in a public existing category', async () => {
		const fake = new FakeDiscord({ channels: [{ id: '300000000000000001', type: 4, name: 'Administration', permission_overwrites: [] }] });
		const result = await setup(fake, ['--apply']);
		assert.match(result.out, /PROPOSE {2}category Administration exists but @everyone can see it/);
		assert.match(result.out, /CONFLICT text #admin-log: must be private/);
		assert.match(result.out, /CONFLICT automod "UITERS · Spam": alert channel ch_admin_log is not available or not private/);
		assert.ok(!fake.channels.some((c) => c.name === 'admin-log'));
		assert.equal(fake.automod.length, 0);
	});
});

describe('seed messages in existing channels', () => {
	const WELCOME = '300000000000000002';
	const title = CONFIG.messages.msg_welcome.title;
	const server = (messages, extra = {}) => new FakeDiscord({
		channels: [
			{ id: '300000000000000001', type: 4, name: 'Welcome', permission_overwrites: [] },
			{ id: WELCOME, type: 0, name: 'chào-mừng', parent_id: '300000000000000001', permission_overwrites: [] },
		],
		messages,
		...extra,
	});
	const stale = () => [
		{ id: '400000000000000001', channel_id: WELCOME, author: { id: BOT }, embeds: [{ title, description: 'Bản cũ: xem #rules.' }] },
		{ id: '400000000000000002', channel_id: WELCOME, author: { id: '900000000000000009' }, embeds: [{ title, description: 'Tin của một thành viên.' }] },
	];
	const toWelcome = (fake) => fake.writes().filter((call) => call.route.startsWith(`/channels/${WELCOME}/messages`));

	it('shows the update in a dry-run and leaves it alone with --apply', async () => {
		const fake = server(stale());
		const dry = await setup(fake);
		assert.match(dry.out, /UPDATE {3}message ".*" in #chào-mừng: the bot's own message differs from config \(needs --apply-messages\)/);
		assert.equal(fake.writes().length, 0);
		const applied = await setup(fake, ['--apply']);
		assert.equal(toWelcome(fake).length, 0, applied.out);
		assert.match(applied.out, /INFO {5}not applied: update message in #chào-mừng \(needs --apply-messages\)/);
	});

	it('edits only the bot\'s own message, then changes nothing on the next run', async () => {
		const fake = server(stale());
		const root = sandbox();
		const first = await setup(fake, ['--apply', '--apply-messages'], { root });
		assert.equal(level(first, 'ERROR').length, 0, first.out);
		const writes = toWelcome(fake);
		assert.deepEqual(writes.map((call) => `${call.method} ${call.route}`), [`patch /channels/${WELCOME}/messages/400000000000000001`]);
		assert.deepEqual(writes[0].body.allowed_mentions, { parse: [] });
		const rules = fake.channels.find((channel) => channel.name === 'nội-quy');
		assert.ok(fake.messages[0].embeds[0].description.includes(`<#${rules.id}>`));
		assert.equal(fake.messages[1].embeds[0].description, 'Tin của một thành viên.');
		assert.equal(fake.messages.filter((message) => message.channel_id === WELCOME).length, 2, 'no second message');

		const total = fake.writes().length;
		const second = await setup(fake, ['--apply', '--apply-messages'], { root });
		assert.equal(fake.writes().length, total, second.out);
		assert.match(second.out, /SKIP {5}message ".*" in #chào-mừng: up to date/);
	});

	it('posts into a channel it did not create only with --apply-messages', async () => {
		const fake = server([]);
		const applied = await setup(fake, ['--apply']);
		assert.equal(toWelcome(fake).length, 0, applied.out);
		assert.match(applied.out, /CREATE {3}message ".*" in #chào-mừng: the bot has no message there \(needs --apply-messages\)/);
		await setup(fake, ['--apply-messages']);
		assert.deepEqual(toWelcome(fake).map((call) => call.method), ['post']);
	});

	it('finds the recorded message under any number of newer ones, and searches again when it was deleted', async () => {
		const fake = server([]);
		const root = sandbox();
		await setup(fake, ['--apply', '--apply-messages'], { root });
		const own = fake.messages.find((message) => message.channel_id === WELCOME);
		for (let i = 0; i < 60; i++) fake.messages.push({ id: fake.id(), channel_id: WELCOME, author: { id: '900000000000000009' }, embeds: [] });
		const found = await setup(fake, [], { root });
		assert.match(found.out, new RegExp(`SKIP {5}message ".*" in #chào-mừng: up to date \\(${own.id}\\)`));
		fake.messages = fake.messages.filter((message) => message !== own);
		const gone = await setup(fake, [], { root });
		assert.match(gone.out, /CREATE {3}message ".*" in #chào-mừng: the bot has no message there/);
	});

	it('plans nothing for a channel whose messages it cannot read', async () => {
		const fake = server(stale(), { unreadable: [WELCOME] });
		const result = await setup(fake, ['--apply', '--apply-messages']);
		assert.match(result.out, /WARNING {2}could not read messages in #chào-mừng \(HTTP 403 code 50001 Missing Access\): it is left alone/);
		assert.equal(toWelcome(fake).length, 0, result.out);
	});
});

describe('preflight', () => {
	it('reports a missing permission and creates nothing that needs it', async () => {
		const fake = new FakeDiscord({ botPermissions: invitePermissions() & ~P.MANAGE_ROLES });
		const result = await setup(fake, ['--apply']);
		assert.equal(result.code, 1);
		assert.match(result.out, /ERROR {4}role Founder: the bot lacks MANAGE_ROLES/);
		assert.ok(!fake.calls.some((call) => call.method === 'post' && call.route.endsWith('/roles')));
		assert.ok(!fake.calls.some((call) => call.method === 'put'), 'onboarding needs MANAGE_ROLES');
	});

	it('warns about Administrator', async () => {
		const result = await setup(new FakeDiscord({ botPermissions: P.ADMINISTRATOR }));
		assert.match(result.out, /WARNING  the bot has Administrator/);
	});

	it('without Community: no forums or onboarding, announcement channels become text', async () => {
		const fake = new FakeDiscord({ features: [] });
		const result = await setup(fake, ['--apply']);
		assert.match(result.out, /WARNING  forum #báo-lỗi: forums need a Community server/);
		assert.match(result.out, /WARNING  onboarding needs a Community server/);
		assert.ok(!fake.channels.some((c) => c.type === 15 || c.type === 5));
		assert.equal(fake.channels.find((c) => c.name === 'thông-báo').type, 0);
		assert.ok(!fake.calls.some((call) => call.method === 'put'));
		assert.match(result.out, /MANUAL {3}Enable Community/);
	});

	it('records an unreadable section and leaves it alone', async () => {
		const fake = new FakeDiscord({ unavailable: { automod: true } });
		const result = await setup(fake, ['--apply']);
		assert.match(result.out, /WARNING  could not read automod \(HTTP 403 code 50013 Missing Permissions\)/);
		assert.equal(fake.automod.length, 0);
	});
});

describe('secrets', () => {
	it('never prints or stores the bot token or the webhook token', async () => {
		const fake = new FakeDiscord();
		const root = sandbox();
		const result = await setup(fake, ['--apply'], { root });
		assert.ok(!result.out.includes(TOKEN), 'token in output');
		assert.ok(!result.out.includes(WEBHOOK_TOKEN), 'webhook token in output');
		const files = [];
		for (const dir of ['state', 'snapshots', 'reports']) for (const name of readdirSync(join(root, dir))) files.push(join(root, dir, name));
		for (const file of files) {
			const text = readFileSync(file, 'utf8');
			assert.ok(!text.includes(TOKEN) && !text.includes(WEBHOOK_TOKEN), `secret in ${file}`);
		}
		const snapshot = files.find((file) => file.includes('snapshots'));
		assert.equal(statSync(snapshot).mode & 0o777, 0o600);
		const secretFile = join(root, CONFIG.webhook.secret_file);
		assert.equal(statSync(secretFile).mode & 0o777, 0o600);
		assert.match(readFileSync(secretFile, 'utf8'), new RegExp(`^DISCORD_PATCH_WEBHOOK_URL=https://discord.com/api/webhooks/\\d+/${WEBHOOK_TOKEN}\\n$`));
	});

	it('redacts a token that shows up in an API error message', async () => {
		const fake = new FakeDiscord({ failures: [{ method: 'post', match: /\/roles$/, error: new FakeApiError(400, 50035, `bad ${TOKEN}`), times: 1 }] });
		const result = await setup(fake, ['--apply']);
		assert.ok(!result.out.includes(TOKEN));
		assert.match(result.out, /bad \[redacted\]/);
	});

	it('names a missing variable without a value', async () => {
		const lines = [];
		const code = await run([], { client: new FakeDiscord(), env: { DISCORD_GUILD_ID: GUILD }, write: (line) => lines.push(line) });
		assert.equal(code, 1);
		assert.match(lines.join('\n'), /DISCORD_BOT_TOKEN is not set/);
	});
});

describe('config safety', () => {
	it('accepts the live config.json and the fresh-server fixture', () => {
		const live = JSON.parse(readFileSync(join(HERE, '..', 'config.json'), 'utf8'));
		assert.deepEqual(validateConfig(live), []);
		assert.deepEqual(validateConfig(CONFIG), []);
	});

	it('refuses a role with permissions before any request', async () => {
		const config = structuredClone(CONFIG);
		config.roles[4].permissions = String(P.ADMINISTRATOR);
		const fake = new FakeDiscord();
		const result = await setup(fake, ['--apply'], { config });
		assert.equal(result.code, 1);
		assert.match(result.out, /ERROR {4}config: role role_player: this tool creates roles without permissions \(found ADMINISTRATOR\)/);
		assert.equal(fake.calls.length, 0);
	});

	it('refuses a message that mentions an unknown channel and a ping role that is not a role', async () => {
		const config = structuredClone(CONFIG);
		config.messages.msg_welcome.description += ' {#ch_missing}';
		config.patch_notes = { ping_role: 'ch_rules', publish: 'yes' };
		const fake = new FakeDiscord();
		const result = await setup(fake, [], { config });
		assert.equal(result.code, 1);
		assert.match(result.out, /config: message msg_welcome: \{#ch_missing\} is not a channel key/);
		assert.match(result.out, /config: patch_notes.ping_role: ch_rules is not a role key/);
		assert.match(result.out, /config: patch_notes.publish must be true or false/);
		assert.equal(fake.calls.length, 0);
	});

	it('refuses a linked role without a condition and an "accepted" note that hides permissions', async () => {
		const config = structuredClone(CONFIG);
		config.roles[4].group = 'linked';
		config.roles[5].accepted = { permissions: 'fine', color: '' };
		config.roles[6].administrator = true;
		const result = await setup(new FakeDiscord(), [], { config });
		assert.match(result.out, /role role_player: a linked role needs its "condition"/);
		assert.match(result.out, /role role_uit_student: "accepted" cannot cover "permissions"/);
		assert.match(result.out, /role role_uit_student: "accepted" color needs a reason/);
		assert.match(result.out, /role role_guest: "administrator" is true or false, on a management role/);
	});

	it('refuses AutoMod punishment and too many forum tags', async () => {
		const config = structuredClone(CONFIG);
		config.automod[0].timeout = 60;
		config.categories[3].channels[0].tags = Array.from({ length: 21 }, (_, i) => `t${i}`);
		const result = await setup(new FakeDiscord(), [], { config });
		assert.match(result.out, /never times out, kicks or bans/);
		assert.match(result.out, /more than 20 forum tags/);
	});
});

describe('events and branding', () => {
	it('creates only approved events, weekly in Asia/Ho_Chi_Minh, once', async () => {
		const config = structuredClone(CONFIG);
		config.events[0].approved = true;
		const fake = new FakeDiscord();
		const root = sandbox();
		await setup(fake, ['--apply'], { root, config });
		assert.equal(fake.events.length, 0, '--apply alone must not create events');
		await setup(fake, ['--apply-events'], { root, config });
		assert.equal(fake.events.length, 1);
		const event = fake.events[0];
		assert.equal(event.name, 'Giải bida hằng tuần');
		assert.equal(event.scheduled_start_time, '2026-12-12T13:00:00.000Z', 'Saturday 20:00 at UTC+7');
		assert.deepEqual(event.recurrence_rule, { start: '2026-12-12T13:00:00.000Z', frequency: 2, interval: 1, by_weekday: [5] });
		assert.equal(event.entity_type, 2);
		await setup(fake, ['--apply-events'], { root, config });
		assert.equal(fake.events.length, 1, 'event created twice');
	});

	it('changes the bot only in this server, and only with --apply-branding', async () => {
		const fake = new FakeDiscord({ nick: 'Old name' });
		const dry = await setup(fake, ['--apply']);
		assert.equal(fake.member.nick, 'Old name');
		assert.match(dry.out, /not applied: bot server profile \(needs --apply-branding\)/);
		await setup(fake, ['--apply-branding']);
		const call = fake.calls.find((c) => c.method === 'patch');
		assert.equal(call.route, `/guilds/${GUILD}/members/@me`);
		assert.equal(call.body.nick, 'Đậu Đậu');
		assert.match(call.body.avatar, /^data:image\/png;base64,/);
		assert.ok(!fake.calls.some((c) => c.route === '/users/@me' && c.method !== 'get'), 'the global profile was changed');
	});
});
