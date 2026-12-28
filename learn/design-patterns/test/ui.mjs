// Thử các luồng chính trong Chromium: PLAYWRIGHT=<thư mục playwright-core> node test/ui.mjs
import { createRequire } from 'node:module';
import assert from 'node:assert/strict';
const { chromium } = createRequire(import.meta.url)(process.env.PLAYWRIGHT || 'playwright-core');
const URL_ = new URL('../dist/index.html', import.meta.url).href;
const browser = await chromium.launch();
let bad = 0;
const flow = (name, fn, opts = {}) => (async () => {
  const ctx = await browser.newContext({ viewport: { width: opts.w || 1280, height: opts.h || 900 }, colorScheme: opts.dark ? 'dark' : 'light', reducedMotion: 'reduce' });
  const page = await ctx.newPage(), errs = [];
  page.setDefaultTimeout(6000);
  page.on('pageerror', e => errs.push(e.message)); page.on('console', m => m.type() === 'error' && !/fonts\.g|ERR_/.test(m.text()) && errs.push(m.text()));
  const go = async r => { await page.evaluate(r => { location.hash = r; }, r); await page.waitForTimeout(60); };
  const btn = t => page.getByRole('button', { name: t, exact: false }).first();
  const state = () => page.evaluate(() => JSON.parse(localStorage.getItem(Object.keys(localStorage).find(k => localStorage[k].startsWith('{"v"'))) || '{}'));
  try { await page.goto(URL_); await fn({ page, go, btn, state, ctx }); assert.deepEqual(errs, []); console.log('đạt  ', name); }
  catch (e) { bad++; console.log('HỎNG ', name, '\n   ', String(e.message).split('\n').slice(0, 6).join('\n    '), errs.join(' | ')); await page.screenshot({ path: `${process.env.SHOTS || '/tmp'}/fail-${bad}.png` }).catch(() => {}); }
  await ctx.close();
})();
const answerAll = async (page, right) => { // làm hết một phiên trắc nghiệm
  for (let i = 0; i < 20 && await page.locator('.option').count(); i++) {
    const q = await page.locator('.quiz .question').innerText();
    const k = await page.evaluate(({ q, right }) => { const D = JSON.parse(document.querySelector('script[type="application/json"]').textContent); const strip = t => t.replace(/[`*]/g, ''); const all = [...D.patterns.flatMap(d => d.quiz), ...D.general.base.flatMap(b => b.asks)]; const it = all.find(x => strip(x.q) === q); const want = it.options.filter(o => !!o.ok === right).map(o => strip(o.t)); return [...document.querySelectorAll('.option')].findIndex(o => want.some(w => strip(o.innerText).includes(w))); }, { q, right });
    await page.locator('.option').nth(k).click(); await page.locator('.quiz .btn.primary').last().click(); await page.waitForTimeout(30);
  }
};
const model = (page, q) => page.evaluate(q => { const D = JSON.parse(document.querySelector('script[type="application/json"]').textContent); const all = [...D.patterns.flatMap(d => d.viva), ...D.general.viva]; for (const v of all) { if (v.q.replace(/[`*]/g, '') === q) return v.model; for (const f of v.follow) if (f.q.replace(/[`*]/g, '') === q) return f.model; } return null; }, q);

await Promise.all([
  flow('lộ trình: bắt đầu chạy đồng hồ, tạm dừng, đánh dấu xong', async ({ page, btn, state, go }) => {
    await btn('Bắt đầu 6 giờ').click(); assert.match(page.url(), /#nen-tang-1/); await page.waitForTimeout(1200);
    assert.notEqual(await page.locator('.timer .num').innerText(), '6:00:00');
    await page.locator('.timer').click(); const t = await page.locator('.timer .num').innerText(); await page.waitForTimeout(1200); assert.equal(await page.locator('.timer .num').innerText(), t);
    await go('lo-trinh'); await page.locator('.plan input').nth(0).check(); assert.ok((await state()).done['plan-base']);
    await page.reload(); assert.ok(await page.locator('.plan input').nth(0).isChecked());
  }),
  flow('lộ trình: đến giờ nghỉ, nút chính đi tiếp chứ không đứng yên', async ({ page, btn, state, go }) => {
    await btn('Bắt đầu 6 giờ').click(); await go('lo-trinh'); for (let i = 0; i < 6; i++) await page.locator('.plan input').nth(i).check();
    await btn('Nghỉ xong, học tiếp').click(); await page.waitForTimeout(80); assert.match(page.url(), /#observer/); assert.ok((await state()).done['plan-rest1']);
  }),
  flow('đoán đầu vào: 9 câu, mọi pattern', async ({ page, go, state }) => {
    await go('dau-vao'); let n = 0; while (await page.locator('.option').count()) { await page.locator('.option').first().click(); await page.locator('.quiz .btn.primary').last().click(); n++; assert.ok(n < 12); }
    assert.equal(n, 9); await page.getByText(/Đúng \d trên 9 câu/).waitFor();
    assert.ok(Object.values((await state()).items).every(x => x.due > Date.now() + 3600000), 'câu đoán không được đến hạn ngay');
  }),
  flow('đi hết 14 bước của đường chính bằng nút Tiếp, không lạc vào Đào sâu', async ({ page, go, state }) => {
    await go('facade'); for (let i = 0; i < 14; i++) { assert.ok(!/facade-4/.test(page.url())); assert.match(page.url(), /#facade/); await page.locator('.pager .btn:last-child').click(); await page.waitForTimeout(40); }
    assert.ok(!/#facade/.test(page.url())); assert.equal(Object.keys((await state()).done).filter(k => k.startsWith('facade')).length, 14);
  }),
  flow('đường chính của cả 9 pattern không có sơ đồ UML, tuần tự hay code chạy từng dòng', async ({ page, go }) => {
    const ids = await page.evaluate(() => JSON.parse(document.getElementById('data').textContent).patterns.map(d => d.id));
    for (const id of ids) for (const s of ['1-1', '1-2', '1-3', '1-4', '1-5', '1-6', '2-1', '2-2', '2-3', '3-1', '3-2', '3-3', '3-4', '3-5']) {
      await go(`${id}-${s}`); assert.equal(await page.locator('svg.uml, svg.seq, .cw, .walk').count(), 0, `${id}-${s} còn sơ đồ hoặc code dài`);
      if (s === '1-3') assert.ok([2, 3].includes(await page.locator('.castbox').count())); if (s === '1-2') { assert.equal(await page.locator('.gist').count(), 2); assert.ok(await page.locator('.gist.new .hot').count() >= 1); }
    }
  }),
  flow('Đào sâu giữ đủ nội dung cũ, không tính vào tiến độ, không đổi chỗ học tiếp', async ({ page, go, state }) => {
    await go('state-2-2'); for (const [s, sel] of [[1, 'svg.uml'], [2, 'svg.seq'], [3, '.cw'], [4, 'svg.uml'], [5, 'svg.seq'], [6, '.walk'], [7, '.principles']]) { await go('state-4-' + s); assert.ok(await page.locator(sel).count() >= 1, 'state-4-' + s); assert.match(await page.locator('.tabs').innerText(), /không bắt buộc/); }
    await page.locator('.pager .btn:last-child').click(); await page.waitForTimeout(60); assert.match(page.url(), /state-3-1/);
    await go('state-2-2'); await go('lo-trinh'); assert.match(await page.locator('#rail a', { hasText: 'State' }).getAttribute('href'), /state-2-2/); assert.ok(!Object.keys((await state()).done).some(k => /^state-[123]/.test(k)), 'Đào sâu không được đánh dấu bước của đường chính');
  }),
  flow('học hết đường chính thì lộ trình báo xong, dù chưa mở Đào sâu', async ({ page, go, ctx }) => {
    await go('command-1-1'); await page.locator('.pager .btn:last-child').click(); // lưu một lần để có sẵn bản ghi
    const kv = await page.evaluate(() => { const k = Object.keys(localStorage).find(k => localStorage[k].startsWith('{"v"')), s = JSON.parse(localStorage[k]), d = JSON.parse(document.getElementById('data').textContent).patterns.find(d => d.id === 'command');
      [6, 3, 5].forEach((n, st) => { for (let i = 1; i <= n; i++) s.done[`command-${st + 1}-${i}`] = 1; }); for (const x of [...d.cards, ...d.quiz.filter(q => q.core), ...d.viva.filter(v => v.kind)]) s.items[x.id] = { box: 1, due: Date.now() + 9e6, last: 1, seen: 1 }; return [k, JSON.stringify(s)]; });
    await page.close(); const p2 = await ctx.newPage(); await p2.addInitScript(kv => { localStorage[kv[0]] = kv[1]; }, kv); await p2.goto(URL_ + '#lo-trinh');
    assert.ok(await p2.locator('.plan li', { hasText: 'Command' }).first().locator('input').isChecked());
  }),
  flow('tiến độ của bản cũ được giữ lại', async ({ page, go, ctx }) => {
    await go('state-1-1'); await page.locator('.pager .btn:last-child').click(); const k = await page.evaluate(() => Object.keys(localStorage).find(k => localStorage[k].startsWith('{"v"'))); await page.close(); const p2 = await ctx.newPage();
    await p2.addInitScript(k => { if (sessionStorage.x) return; sessionStorage.x = 1; localStorage[k] = JSON.stringify({ v: 1, rev: 5, spent: 60000, since: null, step: { state: [2, 6] }, done: { 'state-1-1': 1, 'state-1-3': 1, 'state-1-6': 1, 'state-2-6': 1, 'state-3-3': 1, 'base-2': 1 }, items: { 'sta-c1': { box: 1, due: 9, last: 1, seen: 1 } }, viva: {}, exams: [], draft: null, notes: { state: 'ghi chú cũ' }, theme: null }); }, k);
    await p2.goto(URL_ + '#lo-trinh'); assert.match(await p2.locator('#rail a', { hasText: 'State' }).getAttribute('href'), /state-2-3/); await p2.reload();
    const s = await p2.evaluate(k => JSON.parse(localStorage[k]), k); assert.equal(s.v, 2); assert.deepEqual(Object.keys(s.done).sort(), ['base-2', 'state-1-1', 'state-1-2', 'state-1-4', 'state-1-5', 'state-2-3', 'state-3-3']);
    assert.deepEqual(s.step.state, [2, 3]); assert.equal(s.notes.state, 'ghi chú cũ'); assert.ok(s.items['sta-c1']);
  }),
  flow('trắc nghiệm đúng hết và sai hết', async ({ page, go, state }) => {
    await go('strategy-3-2'); await answerAll(page, true); assert.match(await page.locator('.finish').innerText(), /Đúng (\d+) trên \1 câu/);
    await go('observer-3-2'); await answerAll(page, false); assert.match(await page.locator('.finish').innerText(), /Đúng 0 trên/);
    const it = (await state()).items; assert.ok(Object.entries(it).some(([, x]) => x.last === 0 && x.box === 0));
    await go('tien-do'); assert.match(await page.locator('main').innerText(), /trắc nghiệm trả lời sai/);
  }),
  flow('trắc nghiệm bằng bàn phím', async ({ page, go }) => { await go('state-3-2'); await page.keyboard.press('1'); assert.equal(await page.locator('.option.ok').count(), 1); await page.keyboard.press('Enter'); await page.waitForTimeout(50); assert.equal(await page.locator('.option.ok').count(), 0); }),
  flow('thẻ nhớ: lật, nhớ, quên', async ({ page, go, state }) => {
    await go('command-3-1'); const c = page.locator('.card'); await c.locator('button').first().click(); assert.equal(await page.locator('.card .back').isVisible(), true);
    await page.locator('.card .btn.bad').click(); await page.waitForTimeout(50); assert.equal(Object.values((await state()).items)[0].box, 0);
  }),
  flow('vấn đáp: câu tốt, tick lại, hỏi tiếp, câu cụt, chưa biết', async ({ page, go, btn, state }) => {
    await go('mediator-3-4'); const q = await page.locator('.viva .question').first().innerText();
    await page.locator('textarea').fill('hai từ'); await btn('Chấm câu trả lời').click(); await page.locator('#toast.show').waitFor(); assert.equal(await page.locator('.result').count(), 0);
    await page.locator('textarea').fill(await model(page, q)); await btn('Chấm câu trả lời').click();
    assert.ok(parseFloat(await page.locator('.result .score').first().innerText()) >= 9);
    const before = Object.values((await state()).viva)[0]; await page.locator('.points input').first().uncheck(); const after = Object.values((await state()).viva)[0]; assert.ok(after.last < before.last && after.missing.length === 1);
    assert.equal(Object.values((await state()).items)[0].seen, 1);
    if (await page.locator('.follow').count()) { await page.locator('.follow textarea').fill(await model(page, await page.locator('.follow .question').innerText())); await btn('Trả lời câu này').click(); assert.ok(parseFloat(await page.locator('.follow .score').innerText()) >= 9); }
    await page.locator('.after > .row .btn.primary').click(); await btn('Em chưa biết').click(); assert.match(await page.locator('.result .score').innerText(), /^0/); assert.ok(await page.locator('details.model').getAttribute('open') !== null);
  }),
  flow('ôn tập: câu sai quay lại khi đến hạn', async ({ page, go, ctx }) => {
    await go('builder-3-2'); await page.locator('.option').first().waitFor(); await answerAll(page, false);
    await page.evaluate(() => { const k = Object.keys(localStorage).find(k => localStorage[k].startsWith('{"v"')); const s = JSON.parse(localStorage[k]); for (const x of Object.values(s.items)) x.due -= 3 * 60000; window.__k = [k, JSON.stringify(s)]; });
    const p2 = await ctx.newPage(); const kv = await page.evaluate(() => window.__k); await page.close(); await p2.addInitScript(kv => { if (!sessionStorage.x) { localStorage[kv[0]] = kv[1]; sessionStorage.x = 1; } }, kv);
    await p2.goto(URL_ + '#on-tap'); assert.match(await p2.locator('#rail .badge').innerText(), /^\d+$/); await p2.getByRole('button', { name: /^Ôn \d+ câu/ }).click(); await p2.locator('.session .question').waitFor();
  }),
  ...['Nhanh', 'Toàn bộ'].map(kind => flow('thi thử ' + kind + ': trả lời, hỏi tiếp, tải lại giữa chừng, báo cáo', async ({ page, go, btn, state }) => {
    await go('thi-thu'); await page.locator('.choice', { hasText: kind }).click(); let n = 0, mid = false;
    while (await page.locator('.exam').count()) {
      const q = await page.locator('.exam .question').innerText(); assert.equal(await page.locator('.score').count(), 0, 'không lộ điểm khi đang thi');
      if (n === 1) await btn('Em xin qua câu này').click(); else { await page.locator('.exam textarea').fill(n % 3 ? await model(page, q) : 'Dạ em nghĩ là nó giúp code gọn hơn và dễ bảo trì hơn ạ'); await btn('Em trả lời xong').click(); }
      n++; assert.ok(n < 25); if (n === 3 && !mid) { mid = true; await page.reload(); await btn('Thi tiếp').click(); }
    }
    const s = await state(); assert.equal(s.exams.length, 1); assert.equal(s.exams[0].rows.length, kind === 'Nhanh' ? 4 : 10); assert.equal(s.draft, null);
    if (kind === 'Toàn bộ') assert.equal(new Set(s.exams[0].rows.map(r => r.id.split('-v')[0])).size, 10);
    await page.locator('.examrows summary').first().click(); assert.ok(await page.locator('.examrows blockquote').first().isVisible());
    await page.reload(); await page.getByText('Lần thi gần nhất').waitFor();
  })),
  flow('so sánh: đổi cặp, luyện tình huống', async ({ page, go, btn }) => { await go('so-sanh'); await page.getByLabel('Pattern thứ nhất').selectOption('observer'); await page.getByLabel('Pattern thứ hai').selectOption('mediator'); assert.match(await page.locator('.versusbox').innerText(), /Hỏi để phân biệt/); await page.locator('.pairs').getByRole('button', { name: 'Mediator và Facade' }).click(); assert.equal(await page.getByLabel('Pattern thứ nhất').inputValue(), 'mediator'); assert.match(await page.locator('.versusbox').innerText(), /Facade[\s\S]*Hỏi để phân biệt/); await btn('Bắt đầu 10 tình huống').click(); for (let i = 0; i < 10; i++) { await page.locator('.option').first().click(); await page.locator('.quiz .btn.primary').last().click(); } await page.getByText(/trên 10 câu/).waitFor(); }),
  flow('sơ đồ lớp: xem vai trò, tự kiểm tra', async ({ page, go, btn }) => { await go('strategy-4-1'); assert.equal(await page.locator('.uml .node:not(.off)').count(), 1); await btn('Tiếp').click(); assert.equal(await page.locator('.uml .node:not(.off)').count(), 2); await btn('Hiện hết').click(); await page.locator('.uml .node').first().click(); assert.ok((await page.locator('.info').innerText()).length > 20); await btn('Giấu vai trò').click(); await page.locator('.uml .node').first().click(); await page.locator('.chips button').first().click(); assert.ok(await page.locator('.uml .node.ok, .uml .node.no').count() >= 1); }),
  flow('Template Method: kéo thanh lực bằng chuột', async ({ page, go }) => { await go('template-method-2-2'); for (const mode of [0, 1]) { await page.locator('.simtop .seg').nth(mode).click(); await page.locator('.powerbar').scrollIntoViewIfNeeded(); const b = await page.locator('.powerbar').boundingBox(); await page.mouse.move(b.x + 30, b.y + 10); await page.mouse.down(); await page.mouse.move(b.x + 30, b.y + 90, { steps: 5 }); await page.mouse.up(); await page.waitForTimeout(100); assert.ok(await page.locator('.simlog li').count() >= 3); } }),
  flow('Memento: chạy rồi rớt mạng, bản game tự khớp lại', async ({ page, go, btn }) => {
    await go('memento-2-2'); const gap = async m => { await page.locator('.simtop .seg').nth(m).click(); const b = page.locator('.simstage .btn, .simstage .ibtn').filter({ has: page.locator('svg') }).nth(1); const r = await b.boundingBox(); await page.mouse.move(r.x + 10, r.y + 10); await page.mouse.down(); await page.waitForTimeout(300); await page.evaluate(() => [...document.querySelectorAll('.simstage button')].find(b => /Rớt mạng/.test(b.textContent)).click()); await page.waitForTimeout(700); await page.mouse.up(); await page.waitForTimeout(1500); return parseFloat((await page.locator('.simout strong').first().innerText())); };
    const before = await gap(0), after = await gap(1); assert.ok(before > 5, 'không pattern phải lệch, đang ' + before); assert.ok(after < 2, 'có pattern phải khớp, đang ' + after);
  }),
  flow('nền tối, đổi nền, nhớ lựa chọn', async ({ page }) => { const bg = () => page.evaluate(() => getComputedStyle(document.body).backgroundColor); const a = await bg(); await page.getByLabel('Đổi nền sáng, tối').click(); await page.waitForTimeout(300); const b = await bg(); assert.notEqual(a, b); await page.reload(); assert.equal(await bg(), b); }, { dark: true }),
  flow('điện thoại: mở mục lục, chọn trang, tự đóng', async ({ page }) => { await page.getByLabel('Mở mục lục').click(); await page.locator('#rail').getByText('Cheat sheet').click(); await page.locator('#rail').waitFor({ state: 'hidden' }); assert.match(page.url(), /cheat-sheet/); }, { w: 375, h: 740 }),
  flow('xóa tiến độ cần bấm hai lần', async ({ page, go, btn, state }) => { await go('strategy-1-1'); await page.locator('.pager .btn:last-child').click(); await go('tien-do'); await btn('Xóa toàn bộ tiến độ').click(); assert.ok(Object.keys((await state()).done).length); await btn('Bấm lần nữa').click(); await page.waitForTimeout(80); assert.equal(Object.keys((await state()).done).length, 0); }),
  flow('nội dung người học nhập không chạy như HTML', async ({ page, go, btn }) => { await go('strategy-3-4'); await page.locator('textarea').fill('<img src=x onerror="window.hacked=1"> thử chèn thẻ vào câu trả lời'); await btn('Chấm câu trả lời').click(); assert.equal(await page.evaluate(() => window.hacked), undefined); }),
  flow('nền tảng: làm hết sáu bài chính, tiến độ đầy, hai bài đọc thêm vẫn mở được', async ({ page, go, state }) => {
    await go('nen-tang-1'); for (let i = 1; i <= 6; i++) { assert.match(page.url(), new RegExp('nen-tang-' + i)); assert.ok(await page.locator('.gist').count() === 1); assert.equal(await page.locator('.cw').isVisible(), false); await answerAll(page, true); assert.match(await page.locator('.finish').innerText(), /Đúng 3 trên 3/); await page.locator('.pager .btn:last-child').click(); await page.waitForTimeout(40); }
    assert.match(page.url(), /lo-trinh/); assert.ok(await page.locator('.plan input').first().isChecked()); assert.equal(Object.keys((await state()).items).length, 18);
    for (const i of [7, 8]) { await go('nen-tang-' + i); assert.match(await page.locator('main').innerText(), /không bắt buộc/); await answerAll(page, true); assert.match(await page.locator('.finish').innerText(), /Đúng 3 trên 3/); }
  }),
  flow('thuật ngữ: bấm để xem nghĩa, Esc để đóng, tìm trong danh sách', async ({ page, go }) => {
    await go('strategy-1-3'); const t = page.locator('.term').first(); await t.click(); assert.ok((await page.locator('.termbox').innerText()).length > 20); await page.keyboard.press('Escape'); assert.equal(await page.locator('.termbox').count(), 0);
    await t.click(); await page.locator('h1').click(); assert.equal(await page.locator('.termbox').count(), 0);
    await go('thuat-ngu'); await page.locator('.find').fill('da hinh'); assert.equal(await page.locator('.terms dt').count() > 0 && /đa hình/i.test(await page.locator('.terms dt').first().innerText()), true);
  }),
  flow('code từng dòng: đọc, chạy thử, kết quả in ra', async ({ page, go, btn }) => {
    await go('strategy-4-3'); const cw = page.locator('.cw').nth(1); assert.equal(await cw.locator('.cwmem').isVisible(), false); await cw.getByRole('button', { name: 'Chạy thử' }).first().click(); assert.ok(await cw.locator('.cwmem').isVisible());
    for (let i = 0; i < 40 && !(await cw.getByText('Xem lại từ đầu').count()); i++) await cw.locator('.btn.primary').click(); assert.equal((await cw.locator('.cwout').innerText()).trim(), '90\n50');
  }),
  flow('tập nói: từ sai bị từ chối, điền đủ, giấu từ, sang trả lời miệng', async ({ page, go, btn }) => {
    await go('strategy-3-3'); const say = await page.evaluate(() => JSON.parse(document.getElementById('data').textContent).patterns[0].easy.say);
    await page.locator('.chips .btn', { hasText: say[0].extra[0] }).click(); assert.match(await page.locator('.viva').innerText(), /Chưa khớp/);
    for (const [i, f] of say.entries()) { for (const m of f.text.matchAll(/\[\[(.+?)\]\]/g)) await page.locator('.chips').getByRole('button', { name: m[1], exact: true }).click(); await btn('Giấu từ khóa').click(); await page.locator('.slot').first().click(); await btn(i < 3 ? 'Câu tiếp' : 'Tự trả lời miệng').click(); }
    await page.waitForTimeout(60); assert.match(page.url(), /strategy-3-4/); await btn('Gợi ý dàn ý').click(); assert.ok(await page.locator('.outline').isVisible());
  }),
  flow('câu hỏi nhanh sau câu chuyện', async ({ page, go }) => { await go('strategy-1-1'); await page.locator('.quick .option').first().click(); assert.match(await page.locator('.quick').innerText(), /Chưa đúng/); await page.locator('.quick .option').nth(1).click(); assert.match(await page.locator('.quick').innerText(), /Đúng\./); }),
  ...[1280, 390].map(w => flow(`mọi sơ đồ và đoạn code chạy hết từng bước, không có chữ lạ (${w})`, async ({ page, go }) => {
    page.setDefaultTimeout(20000);
    const ids = await page.evaluate(() => JSON.parse(document.getElementById('data').textContent).patterns.map(d => d.id)), all = [];
    for (const r of [...[1, 2, 3, 4, 5, 6, 7].map(i => 'nen-tang-' + i), ...ids.flatMap(id => ['4-1', '4-2', '4-3', '4-4', '4-5'].map(x => id + '-' + x))]) {
      await go(r); const { bad, n } = await page.evaluate(async () => {
        const bad = []; let n = 0; for (const d of document.querySelectorAll('.step details')) d.open = true; for (const fig of document.querySelectorAll('.cw, figure.fig.wide')) for (let i = 0; i < 40; i++) {
          const say = fig.querySelector('.cwsay, .info, .steptext'), t = say.innerText; n++; if (/\[object|undefined|NaN|\*\*|`/.test(t) || t.length < 8) bad.push(t);
          const node = fig.querySelector('.uml.growing .node.sel'); if (node) { await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))); const a = node.getBoundingClientRect(), b = fig.querySelector('.scroller').getBoundingClientRect(); if (a.left < b.left - 2 || a.right > b.right + 2) bad.push('ô bị khuất: ' + t.slice(0, 30)); }
          const b = [...fig.querySelectorAll('.btn.primary')].find(b => /^(Tiếp|Chạy thử|Bắt đầu|Bước tiếp)$/.test(b.textContent)); if (!b) break; b.click();
        } return { bad, n }; });
      assert.ok(n >= 3, r + ' chỉ có ' + n + ' bước'); all.push(...bad.map(x => r + ': ' + x));
    }
    assert.deepEqual(all, []);
  }, { w })),
]);
await browser.close();
console.log(bad ? `${bad} luồng hỏng` : 'Tất cả đều đạt');
process.exit(bad ? 1 : 0);
