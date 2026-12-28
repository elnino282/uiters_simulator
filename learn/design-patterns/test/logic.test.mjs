// node --test test/
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const load = f => { const m = { exports: {} }; vm.runInThisContext(`(function(module){${readFileSync(new URL('../src/js/' + f, import.meta.url), 'utf8')}\n})`)(m); return m.exports; };
const Grader = load('grader.js'), Scheduler = load('scheduler.js');
const IDS = ['strategy', 'template-method', 'state', 'observer', 'mediator', 'facade', 'command', 'memento', 'builder'];
const P = await Promise.all(IDS.map(async id => (await import(`../content/${id}.mjs`)).default));
const G = (await import('../content/general.mjs')).default;
const MIN = 60000;

const item = { points: [{ id: 'a', w: 6, any: ['đóng gói+thuật toán'] }, { id: 'b', w: 4, any: ['interface'] }], wrong: [{ any: ['context+kế thừa'], fix: 'x' }] };

test('chấm: bỏ dấu, viết hoa vẫn khớp; đủ ý được 10', () => {
  assert.equal(Grader.grade(item, 'Dong goi tung THUAT TOAN vao class rieng sau mot Interface chung').score, 10);
});
test('chấm: thiếu ý thì trừ đúng trọng số', () => {
  const r = Grader.grade(item, 'Mỗi cách làm được đóng gói thành một thuật toán nằm trong class riêng của nó');
  assert.equal(r.score, 6); assert.deepEqual(r.points.map(x => x.hit), [true, false]);
});
test('chấm: câu cụt không quá 4 điểm, câu trống 0 điểm', () => {
  assert.equal(Grader.grade(item, 'đóng gói thuật toán interface').score, 4);
  assert.equal(Grader.grade(item, '').score, 0);
});
test('chấm: nói sai bị trừ 2, nói phủ định thì không', () => {
  assert.equal(Grader.grade(item, 'Đóng gói thuật toán sau interface và Context kế thừa Strategy để dùng nó').score, 8);
  assert.equal(Grader.grade(item, 'Đóng gói thuật toán sau interface, không phải Context kế thừa Strategy đâu ạ').score, 10);
});
test('chấm: từ ngắn không khớp giữa từ khác', () => assert.equal(Grader.has(Grader.norm('đi ngang qua'), 'gắn'), false));

test('mọi câu mẫu tự đạt từ 9 điểm, không dính bẫy hiểu lầm', () => {
  for (const v of [...P.flatMap(d => d.viva), ...G.viva]) {
    const r = Grader.grade(v, v.model); assert.ok(r.score >= 9 && !r.wrong.length, `${v.id}: ${r.score}`);
    for (const f of v.follow || []) assert.ok(Grader.grade(f, f.model).score >= 9, `${v.id} hỏi tiếp: ${f.q}`);
  }
});
test('chấm so sánh: gắn nhầm tên hai pattern thì không có điểm, “A khác B ở chỗ” vẫn là nói về A', () => {
  const it = { points: [{ id: 'a', w: 5, any: ['bên ngoài chọn'] }, { id: 'b', w: 5, any: ['tự chuyển'] }], swap: 'ngược',
    sides: [{ name: ['strategy'], says: ['bên ngoài chọn'] }, { name: ['state'], says: ['tự chuyển'] }] };
  const g = a => Grader.grade(it, a);
  assert.equal(g('Strategy thì bên ngoài chọn cách làm, còn State thì tự chuyển theo luật').score, 10);
  assert.equal(g('State thì bên ngoài chọn cách làm, còn Strategy thì tự chuyển theo luật').score, 0);
  assert.equal(g('State thì bên ngoài chọn cách làm, còn Strategy thì tự chuyển theo luật').wrong[0].fix, 'ngược');
  assert.equal(g('Strategy khác State ở chỗ bên ngoài chọn cách làm, không có luật chuyển').score, 5);
  assert.equal(g('Cái nào tự chuyển theo luật là State, còn bên ngoài chọn cách làm là Strategy').score, 10);
  assert.equal(g('Bên ngoài chọn cách làm là State, còn tự chuyển theo luật là Strategy ạ').score, 0);
  assert.equal(g('State thì tự chuyển theo luật riêng, còn bên ngoài chọn cách làm là Strategy').score, 10);
  assert.equal(g('State không phải do bên ngoài chọn mà tự chuyển theo luật, Strategy thì có').score, 10);
});
test('chấm so sánh: tên pattern đứng cuối câu vẫn hiểu đúng', () => {
  const V = id => P.flatMap(d => d.viva).find(v => v.id === id);
  for (const [id, ok, no] of [
    ['str-v2', 'Khác mục đích ạ. Bên ngoài chọn là Strategy, còn có luật chuyển từ trạng thái này sang trạng thái kia là State', 'Khác mục đích ạ. Bên ngoài chọn là State, còn có luật chuyển từ trạng thái này sang trạng thái kia là Strategy'],
    ['sta-v2', 'Khác mục đích ạ. Bên ngoài chọn là Strategy, còn có luật chuyển từ trạng thái này sang trạng thái kia là State', 'Khác mục đích ạ. Bên ngoài chọn là State, còn có luật chuyển từ trạng thái này sang trạng thái kia là Strategy'],
    ['cmd-v2', 'Làm việc gì là Command, còn làm bằng cách nào là Strategy', 'Làm việc gì là Strategy, còn làm bằng cách nào là Command'],
    ['mem-v2', 'Muốn cất tình trạng thì dùng Memento, còn muốn nhớ việc đã làm rồi làm ngược thì dùng Command.', 'Muốn cất tình trạng thì dùng Command, còn muốn nhớ việc đã làm rồi làm ngược thì dùng Memento.'],
    ['bld-v10', 'Một object riêng làm, để tạo ra món đồ, là Builder. Class con làm, khi class cha gọi xuống, là Template Method.', 'Một object riêng làm, để tạo ra món đồ, là Template Method. Class con làm, khi class cha gọi xuống, là Builder.'],
    ['obs-v2', 'Observer là một chiều, không giống Mediator là có trưởng nhóm đứng ra phân việc', 'Mediator là phát tin một chiều cho nhiều bên. Người đứng giữa ra quyết định, phân việc là Observer'],
  ]) { const s = a => Grader.grade(V(id), a).score; assert.ok(s(ok) >= 6, `${id} đúng mà ${s(ok)}`); assert.equal(s(no), 0, `${id} ngược mà ${s(no)}`); }
});
// Câu trả lời kiểu sinh viên: nói đúng bằng lời thường phải qua, nói lẫn pattern khác thì không.
for (const d of P) test(`chấm câu trả lời thật của sinh viên: ${d.id}`, async () => {
  const A = (await import(`./answers/${d.id}.mjs`)).default;
  for (const v of d.viva.filter(v => v.kind)) {
    const { good, bad = [] } = A[v.id]; assert.ok(good.length >= 3, v.id); if (['la-gi', 'khac'].includes(v.kind)) assert.ok(bad.length >= 2, v.id);
    for (const a of good) assert.ok(Grader.grade(v, a).score >= 7, `${v.id} đúng mà chỉ ${Grader.grade(v, a).score}: ${a}`);
    for (const a of bad) assert.ok(Grader.grade(v, a).score < 7, `${v.id} sai mà được ${Grader.grade(v, a).score}: ${a}`);
  }
});
test('câu lạc đề không được quá nửa điểm', () => {
  const pad = 'Dạ thưa thầy theo em hiểu thì phần này rất quan trọng, nhóm em làm khá kỹ và game chạy tốt, em xin hết ạ';
  for (const v of [...P.flatMap(d => d.viva), ...G.viva]) assert.ok(Grader.grade(v, pad).score < 5, v.id);
});

test('lịch ôn: sai quay lại sau 2 phút, đúng thì giãn dần', () => {
  let x = Scheduler.answer(undefined, 0, 0); assert.equal(x.due, 2 * MIN);
  const due = []; let t = 0; for (let i = 0; i < 5; i++) { t = x.due ?? t; x = Scheduler.answer(x, 1, t); due.push(x.due && (x.due - t) / MIN); }
  assert.deepEqual(due, [8, 25, 60, 150, null]);
  assert.equal(Scheduler.answer(undefined, 1, 0).due, 25 * MIN);
});
test('lịch ôn: sai giữa chừng thì về nấc đầu', () => {
  const x = Scheduler.answer({ box: 3, seen: 4, lapses: 0 }, 0.2, 0); assert.equal(x.box, 0); assert.equal(x.lapses, 1);
});
test('hàng đợi: yếu trước, xen kẽ pattern', () => {
  const it = { a1: { due: 0, last: 0 }, a2: { due: 0, last: 0.1 }, b1: { due: 0, last: 0.4 }, c1: { due: 9e9, last: 0 } };
  assert.deepEqual(Scheduler.queue(it, 1, id => id[0]), ['a1', 'b1', 'a2']);
});
test('nắm vững: chưa làm là 0, đúng hết là 1, vấn đáp nặng nhất', () => {
  for (const d of P) {
    assert.equal(Scheduler.mastery(d, {}).all, 0);
    const all = Object.fromEntries([...d.cards, ...d.quiz, ...d.viva].map(x => [x.id, { last: 1 }]));
    assert.ok(Math.abs(Scheduler.mastery(d, all).all - 1) < 1e-9);
  }
});

test('nội dung: mã câu không trùng, đáp án hợp lệ, đủ các mức hỏi', () => {
  const ids = [...P.flatMap(d => [...d.cards, ...d.quiz, ...d.viva]), ...G.drill, ...G.viva].map(x => x.id);
  assert.equal(new Set(ids).size, ids.length);
  for (const d of P) {
    for (const q of d.quiz) assert.equal(q.options.filter(o => o.ok).length, 1, q.id);
    for (const lv of ['co-ban', 'ung-dung', 'tinh-huong', 'phan-bien']) assert.ok(d.viva.some(v => v.level === lv), `${d.id} thiếu ${lv}`);
  }
  assert.equal(G.plan.reduce((a, x) => a + x.min, 0), 360);
});
test('trắc nghiệm: đáp án đúng không nổi bật vì dài hơn hẳn', () => {
  let longest = 0, n = 0;
  for (const q of P.flatMap(d => d.quiz)) { n++; const ok = q.options.find(o => o.ok).t.length; if (q.options.every(o => o.ok || o.t.length < ok)) longest++; }
  assert.ok(longest / n < 0.6, `đáp án đúng dài nhất ở ${longest}/${n} câu`);
});
test('chấm: có gõ dấu thì phân biệt dấu, gõ không dấu vẫn chấm được', () => {
  const it = { points: [{ id: 'a', w: 10, any: ['thừa'] }] };
  assert.equal(Grader.grade(it, 'dạ thưa thầy em xin trả lời câu này như sau ạ').score, 0);
  assert.equal(Grader.grade(it, 'viết như vậy là thừa vì chỉ có một cách làm').score, 10);
  assert.equal(Grader.grade(it, 'viet nhu vay la thua vi chi co mot cach lam').score, 10);
});
test('chấm: phủ nhận một hiểu lầm thì không bị trừ điểm', () => {
  const it = { points: [{ id: 'a', w: 10, any: ['một phần'] }], wrong: [{ any: ['áp dụng đầy đủ'], fix: '' }] };
  for (const a of ['Đây không phải là áp dụng đầy đủ, chỉ một phần vì thiếu execute', 'Em không nói đây là áp dụng đầy đủ, báo cáo ghi một phần', 'Nhiều bạn nhầm là áp dụng đầy đủ, thật ra chỉ một phần thôi', 'day khong phai la ap dung day du ma chi mot phan']) assert.equal(Grader.grade(it, a).wrong.length, 0, a);
  for (const a of ['Thầy nói đúng, áp dụng đầy đủ chứ không phải một phần', 'Em khẳng định game áp dụng đầy đủ pattern Command này']) assert.equal(Grader.grade(it, a).wrong.length, 1, a);
});
