// The drift report: a server that matches config is clean (exit 0), and each difference of an existing item is one
// PROPOSE line that --apply never acts on.
import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';
import { run } from '../setup.mjs';
import { readSaved } from '../lib/apply.mjs';
import { P, bitsOf, invitePermissions } from '../lib/permissions.mjs';
import { BOT, BOT_ROLE, FakeDiscord, GUILD, TOKEN } from './fake_discord.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const FRESH = JSON.parse(readFileSync(join(HERE, 'fixtures', 'config.fresh.json'), 'utf8'));
FRESH.roles.push({ key: 'role_linked', name: 'Năm 1', group: 'linked', condition: 'year = 1' });
const REPO = join(HERE, '..', '..', '..');

async function setup(fake, config, root, argv = []) {
	const lines = [];
	writeFileSync(join(root, 'config.json'), JSON.stringify(config));
	const code = await run([...argv, '--config', join(root, 'config.json')], {
		client: fake,
		env: { DISCORD_BOT_TOKEN: TOKEN, DISCORD_GUILD_ID: GUILD },
		write: (line) => lines.push(line),
		repo: argv.includes('--apply-branding') ? REPO : root,
		dirs: { state: join(root, 'state'), snapshots: join(root, 'snapshots'), reports: join(root, 'reports') },
	});
	return { code, lines, out: lines.join('\n'), proposals: lines.filter((line) => line.startsWith('PROPOSE')).map((line) => line.slice(9)) };
}

/** A server the tool filled from an empty one, finished by an admin, and its config with every ID pinned. */
async function matching() {
	const root = mkdtempSync(join(tmpdir(), 'uiters-drift-'));
	const config = structuredClone(FRESH);
	const threads = P.CREATE_PUBLIC_THREADS | P.SEND_MESSAGES_IN_THREADS;
	const fake = new FakeDiscord({ nick: 'Đậu Đậu', avatar: 'someavatar', everyonePermissions: P.VIEW_CHANNEL | P.SEND_MESSAGES | P.READ_MESSAGE_HISTORY | threads, botPermissions: invitePermissions() });
	config.categories[0].overwrites[0].deny.push('CREATE_PUBLIC_THREADS', 'SEND_MESSAGES_IN_THREADS');
	delete config.webhook; // its secret file and the avatar are setup.test.mjs's business
	delete config.patch_notes;
	const applied = await setup(fake, config, root, ['--apply']);
	assert.equal(applied.lines.filter((line) => /^(ERROR|CONFLICT)/.test(line)).length, 0, applied.out);
	const { ids } = readSaved(join(root, 'state', `${GUILD}.json`));
	for (const item of [...config.roles, ...config.categories, ...config.categories.flatMap((category) => category.channels)]) if (ids[item.key]) item.id = ids[item.key];
	// The admin's part.
	fake.guild.icon = 'icon';
	fake.guild.features.push('MEMBER_VERIFICATION_GATE_ENABLED');
	fake.guild.rules_channel_id = ids.ch_rules;
	fake.guild.public_updates_channel_id = ids.ch_mod_chat;
	fake.guild.system_channel_id = ids.ch_welcome;
	fake.onboarding.enabled = true;
	Object.assign(fake.roles.find((role) => role.id === ids.role_linked), { managed: true, tags: { guild_connections: null } }); // as Discord does
	for (const role of config.roles.filter((r) => r.group === 'management')) fake.roles.find((r) => r.id === role.id).permissions = String(P.MANAGE_MESSAGES);
	const role = (key) => fake.roles.find((item) => item.id === ids[key]);
	const channel = (key) => fake.channels.find((item) => item.id === ids[key]);
	return { root, config, fake, ids, role, channel, dry: () => setup(fake, config, root) };
}

/** The proposals of a dry-run after `change`. */
async function after(change) {
	const server = await matching();
	change(server);
	const writes = server.fake.writes().length;
	const result = await setup(server.fake, server.config, server.root, ['--apply']);
	assert.equal(server.fake.writes().length, writes, `--apply changed an existing item:\n${result.out}`);
	return result;
}

const only = (result, pattern) => {
	assert.equal(result.proposals.length, 1, result.out);
	assert.match(result.proposals[0], pattern);
	assert.equal(result.code, 2);
};

describe('a server that matches config', () => {
	it('is clean: no proposal, no planned change, no manual step, exit 0', async () => {
		const result = await (await matching()).dry();
		assert.deepEqual(result.proposals, []);
		assert.equal(result.lines.filter((line) => /^(CREATE|UPDATE|MANUAL|ERROR|CONFLICT)/.test(line)).length, 0, result.out);
		assert.equal(result.code, 0, result.out);
	});

	it('exits 2 in a dry-run when something is missing', async () => {
		const { fake, dry } = await matching();
		fake.automod = fake.automod.filter((rule) => rule.trigger_type !== 1);
		const result = await dry();
		assert.match(result.out, /CREATE {3}automod "UITERS · Lừa đảo"/);
		assert.equal(result.code, 2);
	});
});

describe('a part that could not be read', () => {
	it('is not clean: exit 2, although nothing is proposed', async () => {
		for (const argv of [[], ['--apply']]) {
			const { fake, config, root } = await matching();
			fake.unavailable = { automod: true };
			const result = await setup(fake, config, root, argv);
			assert.deepEqual(result.proposals, []);
			assert.match(result.out, /WARNING {2}could not read automod/);
			assert.equal(result.code, 2, result.out);
		}
	});
});

describe('role drift', () => {
	it('proposes colour, hoist and name', async () => {
		only(await after(({ role }) => { role('role_founder').colors = { primary_color: 0 }; }), /^role Founder: colour is none, config has #f2a83b \(Server Settings → Roles → Founder\)/);
		only(await after(({ role }) => { role('role_founder').hoist = false; }), /^role Founder: "Display role members separately" is off, config has it on/);
		only(await after(({ role }) => { role('role_guest').name = 'Khách'; }), /^role Guest: is named "Khách": rename it/);
	});

	it('proposes removing dangerous permissions, except the ones an admin gives a management role', async () => {
		only(await after(({ role }) => { role('role_linked').permissions = String(P.MANAGE_ROLES); }), /^role Năm 1: has MANAGE_ROLES, which config does not allow it/);
		only(await after(({ role }) => { role('role_moderator').permissions = String(P.ADMINISTRATOR); }), /^role Moderator: has ADMINISTRATOR/);
		const allowed = await after(({ role, config }) => {
			role('role_founder').permissions = String(P.ADMINISTRATOR);
			config.roles[0].administrator = true;
		});
		assert.deepEqual(allowed.proposals, []);
		only(await after(({ role }) => { role('role_founder').permissions = String(P.ADMINISTRATOR); }), /^role Founder: has ADMINISTRATOR/);
		only(await after(({ fake }) => { fake.roles[0].permissions = String(BigInt(fake.roles[0].permissions) | P.MENTION_EVERYONE); }), /^role @everyone: has MENTION_EVERYONE: remove/);
		only(await after(({ fake }) => { fake.roles.push({ id: '700000000000000001', name: 'Lạ', position: 1, permissions: String(P.BAN_MEMBERS), managed: false }); }), /^role "Lạ" \(700000000000000001\) is not in config and has BAN_MEMBERS/);
	});

	it('names only Administrator on the role of another bot, without advising config', async () => {
		const other = (permissions) => ({ fake }) => { fake.roles.push({ id: '700000000000000002', name: 'OtherBot', position: 1, permissions: String(permissions), managed: true }); };
		only(await after(other(P.ADMINISTRATOR)), /^role "OtherBot" \(700000000000000002\) belongs to an integration and has ADMINISTRATOR: give it only .* Integrations\)$/);
		assert.deepEqual((await after(other(P.MANAGE_MESSAGES))).proposals, []);
	});

	it('proposes the Links requirement of a linked role that has none', async () => {
		only(await after(({ role }) => { Object.assign(role('role_linked'), { managed: false, tags: undefined }); }), /^role Năm 1: has no Links requirement.*"year = 1"/);
	});
});

describe('an item with a CONFLICT of its own', () => {
	const conflict = async (change, pattern) => {
		const result = await after(change);
		assert.match(result.out, pattern);
		assert.deepEqual(result.proposals, [], result.out);
	};

	it('is not called missing from config in onboarding or in channel permissions', async () => {
		await conflict(({ role }) => { role('role_uit_student').permissions = String(P.MANAGE_MESSAGES); }, /CONFLICT role .*has MANAGE_MESSAGES/);
		await conflict(({ role }) => { role('role_ping_updates').position = 99; }, /CONFLICT role .*sits above the bot/);
		await conflict(({ role }) => { role('role_tester').managed = true; }, /CONFLICT role .*managed by an integration/);
		await conflict(({ channel, ids }) => { channel('ch_patch_notes').parent_id = ids.cat_community; }, /CONFLICT .*exists under category/);
	});
});

describe('channel drift', () => {
	const drop = (item, id) => { item.permission_overwrites = item.permission_overwrites.filter((overwrite) => overwrite.id !== id); };

	it('proposes the bits config denies @everyone, for the category and for a channel that inherits it', async () => {
		const result = await after(({ channel }) => { for (const key of ['cat_welcome', 'ch_rules']) drop(channel(key), GUILD); });
		assert.deepEqual(result.proposals, [
			'category Welcome permissions: @everyone still has SEND_MESSAGES, CREATE_PUBLIC_THREADS, SEND_MESSAGES_IN_THREADS: deny (Edit Category → Permissions)',
			'text #nội-quy permissions: @everyone still has SEND_MESSAGES, CREATE_PUBLIC_THREADS, SEND_MESSAGES_IN_THREADS: deny (Edit Channel → Permissions)',
		]);
	});

	it('accepts the bot\'s permission on its role as well as on the bot itself', async () => {
		const result = await after(({ channel }) => { channel('cat_welcome').permission_overwrites.find((o) => o.id === BOT).id = BOT_ROLE; });
		assert.deepEqual(result.proposals, []);
		only(await after(({ channel }) => drop(channel('cat_welcome'), BOT)), /^category Welcome permissions: allow the bot VIEW_CHANNEL, SEND_MESSAGES, EMBED_LINKS/);
	});

	it('compares a channel with its own overwrites when it has some', async () => {
		only(await after(({ channel, config }) => {
			config.categories[0].channels[1].overwrites = [...config.categories[0].overwrites, { target: 'role_developer', allow: ['SEND_MESSAGES'] }];
			assert.ok(channel('ch_rules'));
		}), /^text #nội-quy permissions: allow Developer SEND_MESSAGES/);
	});

	it('proposes removing a role that may do what config denies @everyone', async () => {
		only(await after(({ channel, ids }) => {
			channel('ch_mod_chat').permission_overwrites.push({ id: ids.role_guest, type: 0, allow: String(P.VIEW_CHANNEL), deny: '0' });
		}), /^text #mod-chat permissions: Guest is allowed VIEW_CHANNEL, which config denies @everyone: remove/);
	});

	it('proposes removing a dangerous permission that config does not declare, with or without config overwrites', async () => {
		only(await after(({ channel }) => {
			channel('ch_general').permission_overwrites = [{ id: GUILD, type: 0, allow: String(P.MENTION_EVERYONE | P.ADD_REACTIONS), deny: '0' }];
		}), /^text #chat-chung permissions: @everyone is allowed MENTION_EVERYONE, which config does not declare: remove \(/);
		const manage = (id) => ({ id, type: 0, allow: String(P.MANAGE_WEBHOOKS), deny: '0' });
		only(await after(({ channel, ids }) => { channel('ch_rules').permission_overwrites.push(manage(ids.role_guest)); }), /^text #nội-quy permissions: Guest is allowed MANAGE_WEBHOOKS, which config does not declare: remove \(/);
		const declared = await after(({ channel, config, ids }) => {
			channel('ch_general').permission_overwrites = [manage(ids.role_moderator)];
			config.categories[1].channels[0].overwrites = [{ target: 'role_moderator', allow: ['MANAGE_WEBHOOKS'] }];
		});
		assert.deepEqual(declared.proposals, []);
	});

	it('proposes a deny on @everyone that config does not declare', async () => {
		only(await after(({ channel }) => {
			channel('ch_general').permission_overwrites = [{ id: GUILD, type: 0, allow: '0', deny: String(P.VIEW_CHANNEL | P.SEND_MESSAGES) }];
		}), /^text #chat-chung permissions: @everyone is denied VIEW_CHANNEL, SEND_MESSAGES, which config does not declare: remove the deny, or add it to config/);
	});

	it('says once that a private channel is public', async () => {
		only(await after(({ channel }) => { channel('ch_mod_chat').permission_overwrites.find((o) => o.id === GUILD).deny = '0'; }), /^text #mod-chat exists but @everyone can see it/);
	});

	it('proposes topic and names', async () => {
		only(await after(({ channel }) => { channel('ch_general').topic = null; }), /^text #chat-chung: the topic is empty, config has "Tán gẫu mọi chủ đề/);
		only(await after(({ channel }) => { channel('ch_general').name = 'general'; }), /^text #chat-chung: is named "general"/);
		only(await after(({ channel }) => { channel('cat_community').name = 'Cộng đồng'; }), /^category Community: is named "Cộng đồng"/);
	});

	it('turns an accepted difference into a SKIP', async () => {
		const result = await after(({ channel, config }) => {
			channel('ch_general').topic = 'Khác';
			config.categories[1].channels[0].accepted = { topic: 'The owner prefers it.' };
		});
		assert.deepEqual(result.proposals, []);
		assert.match(result.out, /SKIP {5}text #chat-chung: the topic is different, .*; accepted: The owner prefers it\./);
	});

	it('proposes pinning an item without an id, matched by its saved ID or its name', async () => {
		only(await after(({ config }) => { delete config.categories[1].channels[0].id; }), /^text #chat-chung: pin "id": "\d+" for ch_general in config\.json/);
	});
});

describe('AutoMod and onboarding drift', () => {
	const rule = (fake, trigger) => fake.automod.find((item) => item.trigger_type === trigger);

	it('proposes state, block, alert, limit and filter', async () => {
		only(await after(({ fake }) => { rule(fake, 1).enabled = false; }), /^automod "UITERS · Lừa đảo": is switched off/);
		only(await after(({ fake }) => { rule(fake, 3).actions = rule(fake, 3).actions.filter((a) => a.type !== 2); }), /^automod "UITERS · Spam": sends no alert to #admin-log/);
		only(await after(({ fake }) => { rule(fake, 3).actions = rule(fake, 3).actions.filter((a) => a.type !== 1); }), /^automod "UITERS · Spam": does not block the message/);
		only(await after(({ fake }) => { rule(fake, 1).trigger_metadata.regex_patterns = []; }), /^automod "UITERS · Lừa đảo": lacks 3 regex pattern\(s\) of config/);
	});

	it('compares and creates a rule that only alerts', async () => {
		const alertOnly = ({ config }) => { const wanted = config.automod.find((item) => item.trigger === 'keyword'); wanted.block = false; delete wanted.block_message; };
		only(await after(alertOnly), /^automod "UITERS · Lừa đảo": blocks the message, config only alerts/);
		assert.equal((await after((all) => { alertOnly(all); rule(all.fake, 1).actions = rule(all.fake, 1).actions.filter((a) => a.type !== 1); })).proposals.length, 0);
	});

	it('compares Discord\'s own mention rule, under any name, and a rule config keeps off', async () => {
		only(await after(({ fake }) => { Object.assign(rule(fake, 5), { name: 'Block Mention Spam' }).trigger_metadata.mention_total_limit = 20; }), /^automod "UITERS · Mention spam": allows 20 mentions, config has 6 \(Server Settings → AutoMod → Block Mention Spam\)/);
		only(await after(({ fake }) => { fake.automod.push({ id: '1', name: 'Từ bị gắn cờ', trigger_type: 4, enabled: true, actions: [] }); }), /^automod "UITERS · Từ ngữ": config keeps it off, but .* "Từ bị gắn cờ" is on/);
	});

	it('proposes only real onboarding differences', async () => {
		only(await after(({ fake }) => { fake.onboarding.prompts.pop(); }), /^onboarding: the question ".*" is missing/);
		only(await after(({ fake }) => { fake.onboarding.prompts[0].options.pop(); }), /^onboarding: the answer ".*" → ".*" is missing/);
		only(await after(({ fake }) => { fake.onboarding.default_channel_ids.shift(); }), /^onboarding: not among the default channels: #chào-mừng/);
		only(await after(({ fake, ids }) => { fake.onboarding.default_channel_ids.push(ids.cat_community); }), /^onboarding: default channels that config does not list: category Community/);
		only(await after(({ fake, ids }) => { fake.onboarding.prompts[0].options[0].role_ids.push(ids.role_guest); }), /^onboarding: the answer ".*" gives the role Guest, which config does not/);
	});
});

describe('manual steps and the avatar', () => {
	it('lists a manual step only while the server needs it', async () => {
		const { fake, role, dry } = await matching();
		fake.guild.icon = null;
		fake.onboarding.enabled = false;
		fake.guild.features = ['COMMUNITY', 'NEWS'];
		role('role_moderator').permissions = '0';
		const manual = (await dry()).lines.filter((line) => line.startsWith('MANUAL'));
		assert.equal(manual.length, 4, manual.join('\n'));
		assert.ok(manual.some((line) => line.includes('none yet: Moderator)')));
	});

	it('replaces a server avatar only when it recorded another one', async () => {
		const { fake, root, config } = await matching();
		const saved = join(root, 'state', `${GUILD}.json`);
		writeFileSync(saved, JSON.stringify({ ...readSaved(saved), branding_avatar: 'ouravatar' }));
		assert.match((await setup(fake, config, root)).out, /CREATE {3}bot server profile: replace the server avatar/);
		fake.member.avatar = 'ouravatar';
		assert.match((await setup(fake, config, root)).out, /SKIP {5}bot server profile/);
	});
});

describe('a new channel in an existing category', () => {
	const added = { key: 'ch_status', name: 'trạng-thái', type: 'text' };

	it('shows what @everyone can do there', async () => {
		const { fake, config, root, channel } = await matching();
		channel('cat_welcome').permission_overwrites.find((o) => o.id === BOT).allow = String(bitsOf(['VIEW_CHANNEL', 'SEND_MESSAGES', 'EMBED_LINKS', 'CREATE_PUBLIC_THREADS', 'SEND_MESSAGES_IN_THREADS']));
		config.categories[0].channels.push(added);
		const result = await setup(fake, config, root);
		assert.match(result.out, /CREATE {3}text #trạng-thái in Welcome: @everyone can read, not send$/m);
	});

	it('warns when it needs permissions that the bot lacks in the category, existing or new', async () => {
		const { fake, config, root } = await matching();
		config.categories[0].channels.push(added);
		const warning = /in Welcome: @everyone can read, not send; WARNING: Discord may refuse it, because the bot lacks CREATE_PUBLIC_THREADS, SEND_MESSAGES_IN_THREADS in Welcome: if it does, create the channel by hand$/m;
		assert.match((await setup(fake, config, root)).out, warning);
		const fresh = structuredClone(FRESH);
		fresh.categories[0].overwrites = config.categories[0].overwrites;
		const threads = P.CREATE_PUBLIC_THREADS | P.SEND_MESSAGES_IN_THREADS;
		const empty = new FakeDiscord({ everyonePermissions: P.VIEW_CHANNEL | P.SEND_MESSAGES | threads });
		assert.match((await setup(empty, fresh, mkdtempSync(join(tmpdir(), 'uiters-drift-')))).out, warning);
	});

	it('warns when it copies permissions that differ from config', async () => {
		const { fake, config, root, channel } = await matching();
		channel('cat_welcome').permission_overwrites = [];
		config.categories[0].channels.push(added);
		const result = await setup(fake, config, root);
		assert.match(result.out, /CREATE {3}text #trạng-thái in Welcome: @everyone can send; WARNING: it copies the live permissions of Welcome, which differ from config/);
	});
});

describe('the live config.json', () => {
	it('declares the read-only info channels and the leaderboard', () => {
		const live = JSON.parse(readFileSync(join(HERE, '..', 'config.json'), 'utf8'));
		const find = (key) => live.categories.flatMap((category) => [category, ...category.channels]).find((item) => item.key === key);
		const bits = (item, target, field) => bitsOf(item.overwrites.find((overwrite) => overwrite.target === target)?.[field]);
		const locked = bitsOf(['SEND_MESSAGES', 'CREATE_PUBLIC_THREADS', 'CREATE_PRIVATE_THREADS', 'SEND_MESSAGES_IN_THREADS']);
		for (const key of ['cat_welcome', 'ch_patch_notes', 'ch_leaderboard']) assert.equal(bits(find(key), '@everyone', 'deny'), locked, key);
		assert.equal(bits(find('ch_patch_notes'), '@bot', 'allow'), bits(find('cat_welcome'), '@bot', 'allow') | P.MANAGE_MESSAGES);
		assert.equal(bits(find('cat_welcome'), 'role_developer', 'allow'), P.SEND_MESSAGES);
		assert.equal(bits(find('ch_leaderboard'), 'role_developer', 'allow'), 0n);
		for (const item of [...live.roles, ...live.categories, ...live.categories.flatMap((category) => category.channels)]) assert.match(item.id ?? '', /^\d{17,20}$/, `${item.key} is not pinned`);
	});
});
