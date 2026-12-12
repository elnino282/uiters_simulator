// The avatar upscale, time zones, permission math and redaction.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';
import { P, everyoneCan, invitePermissions, namesOf } from '../lib/permissions.mjs';
import { avatarDataUri, decodePng, encodePng, scaleNearest } from '../lib/png.mjs';
import { Redactor } from '../lib/redact.mjs';
import { nextWeekly, zonedToUtc } from '../lib/time.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const PORTRAIT = join(HERE, '..', '..', '..', 'game/assets/ui/login/ui_portrait_dau_dau_v01.png');

describe('Đậu Đậu avatar', () => {
	it('is the portrait scaled by whole pixels, every block one source colour', () => {
		const source = decodePng(readFileSync(PORTRAIT));
		assert.deepEqual([source.width, source.height], [88, 88]);
		const uri = avatarDataUri(readFileSync(PORTRAIT), 6);
		const scaled = decodePng(Buffer.from(uri.split(',')[1], 'base64'));
		assert.deepEqual([scaled.width, scaled.height], [528, 528]);
		for (let y = 0; y < 528; y++) {
			for (let x = 0; x < 528; x++) {
				const s = (Math.floor(y / 6) * 88 + Math.floor(x / 6)) * 4;
				const d = (y * 528 + x) * 4;
				for (let c = 0; c < 4; c++) if (scaled.rgba[d + c] !== source.rgba[s + c]) assert.fail(`pixel ${x},${y} differs`);
			}
		}
	});

	it('round-trips through the encoder', () => {
		const image = { width: 2, height: 2, rgba: Uint8Array.from([1, 2, 3, 255, 4, 5, 6, 128, 7, 8, 9, 0, 10, 11, 12, 255]) };
		assert.deepEqual(decodePng(encodePng(image)), image);
		assert.throws(() => scaleNearest(image, 1.5));
	});
});

describe('time', () => {
	it('converts Asia/Ho_Chi_Minh wall time to UTC', () => {
		assert.equal(new Date(zonedToUtc(2026, 12, 12, 20, 0, 'Asia/Ho_Chi_Minh')).toISOString(), '2026-12-12T13:00:00.000Z');
	});

	it('finds the next weekday at least an hour ahead', () => {
		const saturday8pm = Date.parse('2026-12-12T13:00:00Z');
		assert.equal(nextWeekly(Date.parse('2026-12-10T08:00:00Z'), 'saturday', '20:00', 'Asia/Ho_Chi_Minh'), saturday8pm);
		assert.equal(nextWeekly(saturday8pm - 30 * 60_000, 'saturday', '20:00', 'Asia/Ho_Chi_Minh'), saturday8pm + 7 * 86_400_000);
	});
});

describe('permissions', () => {
	it('the invite asks for no Administrator and no moderation power', () => {
		const names = namesOf(invitePermissions());
		for (const name of ['ADMINISTRATOR', 'KICK_MEMBERS', 'BAN_MEMBERS', 'MODERATE_MEMBERS']) assert.ok(!names.includes(name), name);
		assert.ok(names.includes('MANAGE_ROLES') && names.includes('CREATE_EVENTS'));
	});

	it('reads @everyone overwrites', () => {
		const base = String(P.VIEW_CHANNEL | P.SEND_MESSAGES);
		assert.equal(everyoneCan('1', base, [], ['VIEW_CHANNEL', 'SEND_MESSAGES']), true);
		assert.equal(everyoneCan('1', base, [{ id: '1', allow: '0', deny: String(P.VIEW_CHANNEL) }]), false);
		assert.equal(everyoneCan('1', base, [{ id: '2', allow: '0', deny: String(P.VIEW_CHANNEL) }]), true);
	});
});

describe('redaction', () => {
	it('removes registered secrets, webhook URLs and token-shaped strings', () => {
		const redactor = new Redactor().add('my-very-secret-value');
		assert.equal(redactor.text('x my-very-secret-value y'), 'x [redacted] y');
		assert.match(redactor.text('see https://discord.com/api/webhooks/123/abcDEF_123-x'), /\[redacted webhook URL\]/);
		assert.match(redactor.text('MTAwMDAwMDAwMDAwMDAwMDAy.GfakeT.abcdefghijklmnopqrstuvwxyz0123456789AB'), /\[redacted token\]/);
		assert.deepEqual(redactor.object({ id: '1', token: 'abc', nested: [{ url: 'u', name: 'n' }] }), { id: '1', token: '[redacted]', nested: [{ url: '[redacted]', name: 'n' }] });
	});
});
