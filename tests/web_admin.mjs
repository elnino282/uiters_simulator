// Run by test_admin_page.py: the pure functions of the admin page (PD-125), game/web/admin/lib.js. No page, no network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// Through a data: URL, since Node takes a .js file outside a package for CommonJS.
const lib = await import(`data:text/javascript,${encodeURIComponent(readFileSync(process.argv[2], 'utf8'))}`);

// --- searching ---
assert.equal(lib.plain('Đường ĐI'), 'duong di');
assert.ok(lib.holdsWords('Nguyễn Đạt', 'dat nguyen'));
assert.ok(!lib.holdsWords('Nguyễn Đạt', 'dat tran'));
assert.equal(lib.ago(0, 59 * 60), '59 phút');
assert.equal(lib.ago(0, 47 * 3600), '47 giờ');
assert.equal(lib.ago(0, 48 * 3600), '2 ngày');
assert.equal(lib.ago(100, 0), '0 phút');
assert.equal(lib.changesText({ added: 1, changed: 0, hidden: 2, shown: 0, removed: 0 }), '1 câu mới, 2 câu ẩn');
assert.equal(lib.changesText({ added: 0, changed: 0, hidden: 0, shown: 0, removed: 0 }), 'không khác bộ đang dùng');

// --- reports ---
const reports = [{ id: 1, target: 7, reason: 'Spam' }, { id: 2, target: 8, reason: 'Spam' }, { id: 3, target: 7, reason: 'Quấy rối' }, { id: 4, target: 7, reason: 'Spam' }];
assert.deepEqual(lib.groupReports(reports).map((group) => [group.target, group.rows.map((row) => row.id)]), [[7, [1, 3, 4]], [8, [2]]]);
assert.equal(lib.reasonsOf(lib.groupReports(reports)[0].rows), 'Spam, Quấy rối');
assert.equal(lib.reasonsOf([]), '');

// --- questions ---
const question = (id, more) => ({ id, subject: 'net', category: 'tech', difficulty: 3, text: 'TCP là gì?', choices: ['Một', 'Hai', 'Ba', 'Bốn'], answer: 1, why: 'Vì', note: '', hidden: false, ...more });
const questions = [question('q_net_001'), question('q_net_002', { hidden: true, difficulty: 13 }), question('q_uit_001', { subject: 'uit', category: 'student', text: 'Tòa nào?' }),
	question('q_uit_002', { subject: 'uit', category: 'student' }), question('q_uit_003', { subject: 'uit', category: 'viet' })];
const all = { text: '', subject: '', category: '', level: '', state: '' };
const found = (filter) => lib.filterQuestions(questions, { ...all, ...filter }, new Map([['q_uit_001', {}]])).map((row) => row.id);
assert.equal(found({}).length, 5);
assert.deepEqual(found({ text: '  ' }).length, 5);
assert.deepEqual(found({ level: '3', subject: 'net' }), ['q_net_001']);
assert.deepEqual(found({ state: 'hidden' }), ['q_net_002']);
assert.equal(found({ state: 'shown' }).length, 4);
assert.deepEqual(found({ state: 'draft' }), ['q_uit_001']);
assert.deepEqual(found({ text: 'toa nao' }), ['q_uit_001']);
assert.deepEqual(found({ text: 'q_net_001' }), ['q_net_001']);
assert.deepEqual(lib.usualCategories(questions), { net: 'tech', uit: 'student' });

const names = { tech: 'Công nghệ', viet: 'Việt Nam' };
assert.deepEqual(lib.questionChanges(questions[0], question('q_net_001'), names), []);
assert.deepEqual(lib.questionChanges(questions[0], question('q_net_001', { category: 'viet', answer: 2, note: undefined }), names),
	[{ name: 'Đáp án đúng', before: 'B. Hai', after: 'C. Ba' }, { name: 'Chủ đề', before: 'Công nghệ', after: 'Việt Nam' }]);

// --- daily challenges ---
const challenge = (more) => ({ id: 'a', text: 'Vào 5 quả', game: 'piano', metric: 'makes', target: 5, total: false, min_accuracy: 0, reward: 5, enabled: true, ...more });
assert.ok(!lib.missesTarget(challenge()));
assert.ok(lib.missesTarget(challenge({ target: 8 })));
assert.ok(lib.missesTarget(challenge({ text: 'Vào 15 quả' })));
assert.ok(!lib.missesTarget(challenge({ text: 'Chơi một lượt', metric: 'rounds', target: 1 })));
assert.ok(lib.missesTarget(challenge({ text: 'Chơi hai lượt', metric: 'rounds', target: 2 })));
assert.deepEqual(lib.challengeChanges(challenge(), undefined), ['thử thách mới']);
assert.deepEqual(lib.challengeChanges(challenge({ text: ' Vào 5 quả ' }), challenge()), []);
assert.deepEqual(lib.challengeChanges(challenge({ text: 'Vào\u00a05 quả' }), challenge({ text: 'Vào\u00a05 quả' })), [], 'the server keeps such a space');
assert.deepEqual(lib.challengeChanges(challenge({ target: 8, reward: NaN, enabled: false }), challenge()), ['tắt', 'mục tiêu 5 → 8', 'thưởng 5 → trống']);
assert.ok(lib.sameChallenges([challenge({ id: '' })], [challenge({ id: 'new' })]));
assert.ok(!lib.sameChallenges([challenge()], [challenge({ target: 6 })]));
assert.ok(!lib.sameChallenges([challenge()], []));
