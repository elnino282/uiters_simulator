// Run by test_admin_page.py: the pure functions of the admin page (PD-125, PD-128), game/web/admin/lib.js. No page, no network.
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
assert.equal(lib.lockReason(reports.slice(0, 2)), 'spam');
assert.equal(lib.lockReason(reports), '');
assert.equal(lib.lockReason([], { detail: { why: 'cheating' } }), 'cheating');
assert.equal(lib.lockReason([], { detail: { why: 'toString' } }), '');
assert.equal(lib.lockReason([], undefined), '');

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

// --- numbers ---
const day = lib.dayOfDate('2026-12-25');
assert.equal(day, 20812);
assert.equal(lib.dateOfDay(day), '2026-12-25');
assert.ok(Number.isNaN(lib.dayOfDate('25/12/2026')) && Number.isNaN(lib.dayOfDate('')) && Number.isNaN(lib.dayOfDate(undefined)));
assert.deepEqual(lib.rangeOf('7', day), { first: day - 7, last: day - 1, days: 7, text: '7' }, 'a number of days ends yesterday');
assert.deepEqual(lib.rangeOf('2026-12-25_2026-12-25', day), { first: day, last: day, days: 1, text: '2026-12-25_2026-12-25' });
for (const wrong of ['0', '91', '-1', 'x', '', '2026-12-26_2026-12-26', '2026-12-25_2026-12-24', '2026-09-01_2026-12-25', '2026-12-01', '2026-02-31_x']) assert.equal(lib.rangeOf(wrong, day), null, wrong);
assert.deepEqual(lib.byDay([{ day: 11, count: 4 }, { day: 13, count: 2 }], 10, 13), [0, 4, 0, 2]);
assert.equal(lib.byDay(null, 1, 2), null, 'no answer is no zero');
assert.equal(lib.mean([]), null);
assert.equal(lib.rate(19, 19), null, 'too few for a share');
assert.equal(lib.rate(5, 20), 0.25);
assert.deepEqual(lib.change(30, 20), { way: 1, share: 0.5, by: 10 });
assert.deepEqual(lib.change(3, 5), { way: -1, share: null, by: -2 });
assert.equal(lib.change(null, 5), null);

const usual = Array.from({ length: 20 }, (_, i) => 20 + (i % 3));
assert.deepEqual(lib.oddDays([...usual, 21, 60, 4]), [{ at: 21, value: 60, low: 16, high: 26 }, { at: 22, value: 4, low: 16, high: 26 }]);
assert.deepEqual(lib.oddDays([...Array(28).fill(null), ...usual.slice(0, 13), 60]), [], 'nor when they are not known');
assert.deepEqual(lib.oddDays([1, 1, 1, 90]), [], 'too few days before to know what is usual');
assert.deepEqual(lib.oddDays([...usual, 60], 21), [], 'only from the day asked for');
assert.deepEqual(lib.oddDays(Array(20).fill(0).concat(4)), [], 'four people are no event');

const born = [{ day: 100, count: 10 }, { day: 101, count: 5 }, { day: 106, count: 4 }, { day: null, count: 900 }];
const kept = [{ born: 100, after: 0, count: 10 }, { born: 100, after: 1, count: 6 }, { born: 101, after: 1, count: 1 }, { born: 100, after: 7, count: 2 }, { born: 106, after: 1, count: 1 }];
assert.deepEqual(lib.keptAfter(born, kept, 100, 106, 1, 110), { kept: 8, of: 19 });
assert.deepEqual(lib.keptAfter(born, kept, 100, 106, 1, 107), { kept: 7, of: 15 }, 'the last ones have not had their next day yet');
assert.deepEqual(lib.keptAfter(born, kept, 100, 106, 7, 108), { kept: 2, of: 10 });
assert.deepEqual(lib.keptAfter(born, kept, 100, 106, 30, 110), { kept: 0, of: 0 });
assert.deepEqual(lib.cohorts(born, kept, 100, 106, [1, 7], 108).map((group) => [group.first, group.last, group.size, group.cells[0].kept, group.cells[1].of]), [[100, 100, 10, 6, 10], [101, 101, 5, 1, 0], [106, 106, 4, 1, 0]]);
// 20805 is Friday 2026-12-18: the first week ends on Sunday the 20th, the next begins on Monday.
assert.deepEqual(lib.cohorts([{ day: 20805, count: 1 }, { day: 20808, count: 2 }], [], 20805, 20819, [1], 20830).map((group) => [group.first, group.last, group.size]), [[20805, 20807, 1], [20808, 20814, 2]]);

assert.deepEqual(lib.ticks(100), [0, 25, 50, 75, 100]);
assert.deepEqual(lib.ticks(7), [0, 2, 4, 6, 8]);
assert.deepEqual(lib.ticks(1), [0, 1]);
assert.deepEqual(lib.ticks(0.5), [0, 0.2, 0.4, 0.6]);
for (const most of [0.03, 1, 2, 3, 9, 11, 47, 312, 1999, 30001]) {
	const steps = lib.ticks(most);
	assert.ok(steps.at(-1) >= most && steps.length <= 6 && steps[0] === 0, `ticks to ${most}: ${steps}`);
	assert.ok(most < 1 || steps.every(Number.isInteger), `whole numbers to ${most}: ${steps}`);
}
assert.equal(lib.csv(['Ngày', 'Số'], [['a,"b"', 1], ['=1+1', null], ['-x', -2]]), '\ufeffNgày,Số\r\n"a,""b""",1\r\n\'=1+1,\r\n\'-x,-2\r\n');
