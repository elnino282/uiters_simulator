// Các trang. Mỗi hàm trả về { title, body }.
const now = () => Date.now();
const dueCount = () => Object.values(S.items).filter(x => Scheduler.isDue(x, now())).length;
const masteryOf = id => Scheduler.mastery(PATTERN[id], S.items);
const pct = v => Math.round(v * 100) + '%';

// --- lộ trình ---
function stageDone(id, st) {
  const d = PATTERN[id];
  if (st === 3) { const need = [...d.cards, ...d.quiz.filter(x => x.core), ...d.viva.filter(x => x.core)]; return need.filter(x => S.items[x.id]).length / need.length; }
  const n = STAGES[st - 1].steps.length; let k = 0;
  for (let i = 1; i <= n; i++) if (S.done[stepKey(id, st, i)]) k++;
  return k / n;
}
function planShare(x) {
  if (S.done['plan-' + x.id]) return 1;
  if (x.kind === 'base') return baseShare();
  if (x.kind !== 'pattern') return 0;
  return MAIN.reduce((a, st) => a + stageDone(x.pattern, st.n) * st.min, 0) / MAIN.reduce((a, st) => a + st.min, 0);
}
const planTitle = x => x.kind === 'pattern' ? PATTERN[x.pattern].name : x.t;
function nextStepOf(id) {
  for (const st of MAIN) {
    if (stageDone(id, st.n) >= 1) continue;
    if (st.n === 3) { const d = PATTERN[id]; return hrefOf(id, 3, d.cards.some(c => !S.items[c.id]) ? 1 : d.quiz.some(q => q.core && !S.items[q.id]) ? 2 : S.done[stepKey(id, 3, 3)] ? 4 : 3); }
    for (let i = 1; i <= st.steps.length; i++) if (!S.done[stepKey(id, st.n, i)]) return hrefOf(id, st.n, i);
  }
  return hrefOf(id, 3, 5);
}
const planHref = x => x.kind === 'pattern' ? nextStepOf(x.pattern) : x.kind === 'base' ? baseHref() : x.href;
const nextPlan = () => G.plan.find(x => planShare(x) < 1);
function pace() {
  const spent = elapsed() / 60000, done = G.plan.reduce((a, x) => a + x.min * planShare(x), 0);
  return { spent, done, late: Math.round(spent - done) };
}

function pageHome() {
  const pc = pace(), next = nextPlan(), fresh = !S.since && S.spent === 0;
  const strip = h('div', { cls: 'strip', role: 'img', 'aria-label': `Đã xong khoảng ${Math.round(pc.done)} trên 360 phút của lộ trình` });
  let at = 0;
  const rows = G.plan.map(x => {
    const share = planShare(x), start = at; at += x.min;
    strip.append(h('i', { cls: `k-${x.kind}` + (share >= 1 ? ' done' : ''), style: `flex-grow:${x.min}` }, share > 0 && share < 1 && h('b', { style: `width:${share * 100}%` })));
    const tick = h('input', { type: 'checkbox', checked: share >= 1, 'aria-label': `Đánh dấu xong: ${planTitle(x)}`, onchange: e => { if (e.target.checked) S.done['plan-' + x.id] = now(); else delete S.done['plan-' + x.id]; save(); render(true); } });
    const m = x.kind === 'pattern' && masteryOf(x.pattern).all, body = [h('b', {}, planTitle(x)), h('span', { cls: 'soft' }, x.kind === 'pattern' ? span(PATTERN[x.pattern].where) : x.why)];
    return h('li', { cls: `k-${x.kind}` + (share >= 1 ? ' done' : '') + (x === next ? ' next' : '') }, h('time', { cls: 'num' }, `${Math.floor(start / 60)}:${String(start % 60).padStart(2, '0')}`), tick,
      x.kind === 'rest' ? h('div', { cls: 'what' }, body) : h('a', { cls: 'what', href: planHref(x) }, body), x.kind === 'pattern' ? cells(m, `Nắm vững ${pct(m)}`) : h('span'), h('span', { cls: 'num soft' }, x.min + ' phút'));
  });
  if (pc.spent > 0) strip.append(h('u', { style: `left:${clamp(pc.spent / 360, 0, 1) * 100}%`, title: 'Bạn đang ở đây theo đồng hồ' }));
  const start = btn(fresh ? 'Bắt đầu 6 giờ' : next?.kind === 'rest' ? 'Nghỉ xong, học tiếp' : S.since ? 'Học tiếp' : 'Chạy lại đồng hồ và học tiếp', () => {
    let to = next;
    if (to?.kind === 'rest') { S.done['plan-' + to.id] = now(); save(); to = nextPlan(); }
    if (!S.since) toggleTimer(true);
    location.hash = to ? planHref(to) : '#thi-thu';
  }, 'primary large');
  const say = fresh ? null : pc.late > 15 ? `Bạn đang chậm khoảng ${pc.late} phút so với kế hoạch. Từ giờ chỉ làm câu cốt lõi, đừng mở Đào sâu, và đừng bỏ phần trả lời miệng.` : pc.late < -10 ? `Bạn đang nhanh hơn kế hoạch khoảng ${-pc.late} phút. Dành phần dư cho các câu phản biện.` : 'Bạn đang đi đúng nhịp.';
  return { title: 'Lộ trình', body: [
    h('div', { cls: 'hero' }, h('h1', {}, 'Chín pattern, sáu giờ'), p('Bắt đầu từ sáu bài nền tảng, chưa vững lập trình hướng đối tượng vẫn theo được. Mỗi pattern mở đầu bằng một chuyện đời thường, rồi tới ý chính, rồi tới game, cuối cùng là tập trả lời miệng. Sơ đồ và code dài nằm ở tab Đào sâu, không bắt buộc.', 'lead'),
      h('div', { cls: 'row' }, start, next && h('span', { cls: 'soft' }, next.kind === 'pattern' || next.kind === 'rest' ? `Tiếp theo: ${planTitle(next)}` : `Tiếp theo: ${low(next.t)}`)), say && p(say, pc.late > 15 ? 'bad' : 'soft')),
    strip, h('div', { cls: 'striplabels num soft' }, ['0', '1 giờ', '2 giờ', '3 giờ', '4 giờ', '5 giờ', '6 giờ'].map(t => h('span', {}, t))),
    h('ol', { cls: 'plan' }, rows)] };
}

// --- trang pattern ---
function pagePattern(id, st, i) {
  const d = PATTERN[id], stage = STAGES[st - 1], n = stage.steps.length, key = stepKey(id, st, i);
  if (!stage.optional) S.step[id] = [st, i];
  const tabs = h('div', { cls: 'tabs', role: 'navigation', 'aria-label': 'Các chặng' }, STAGES.map(x => h('a', { href: hrefOf(id, x.n, 1), cls: x.optional ? 'extra' : '', 'aria-current': x.n === st ? 'page' : null }, h('b', {}, x.t), x.optional ? h('span', { cls: 'soft' }, 'không bắt buộc') : h('span', { cls: 'soft num' }, stageDone(id, x.n) >= 1 ? 'xong' : `khoảng ${x.min} phút`), x.optional ? '' : h('i', { style: `width:${stageDone(id, x.n) * 100}%` }))));
  const steps = h('ol', { cls: 'stepnav', 'aria-label': 'Các bước' }, stage.steps.map((t, k) => h('li', {}, h('a', { href: hrefOf(id, st, k + 1), 'aria-current': k + 1 === i ? 'step' : null, cls: S.done[stepKey(id, st, k + 1)] ? 'done' : '' }, t))));
  const go = href => { markDone(key); location.hash = href; };
  const at = ORDER.indexOf(id), prev = i > 1 ? [hrefOf(id, st, i - 1), stage.steps[i - 2]] : st > 1 && !stage.optional ? [hrefOf(id, st - 1, STAGES[st - 2].steps.length), STAGES[st - 2].t] : null;
  const next = i < n ? [hrefOf(id, st, i + 1), stage.steps[i]] : stage.optional ? [hrefOf(id, 3, 1), 'Về Vấn đáp'] : st < 3 ? [hrefOf(id, st + 1, 1), STAGES[st].t] : (() => { const k = G.plan.findIndex(x => x.pattern === id), nx = G.plan[k + 1]; return nx.kind === 'rest' ? [planHref(G.plan[k + 2]), planTitle(G.plan[k + 2])] : [planHref(nx), planTitle(nx)]; })();
  const art = markTerms(h('article', { cls: `step s${st}${i}` }, h('h2', {}, stage.steps[i - 1]), STEP[`${st}-${i}`](d, go)));
  return { title: `${d.name}: ${stage.steps[i - 1].toLowerCase()}`, body: [
    h('div', { cls: 'phead' }, h('h1', {}, d.name), p(d.easy.short, 'soft')), tabs, steps,
    art, st !== 3 ? askMore(art, d.name) : '',
    h('nav', { cls: 'pager', 'aria-label': 'Chuyển bước' }, prev ? h('a', { cls: 'btn', href: prev[0] }, icon('left', 18), prev[1]) : h('span'), btn([next[1], icon('right', 18)], () => go(next[0]), st === 3 && i < n ? '' : 'primary'))] };
}

// --- đoán đầu vào ---
function pagePretest() {
  const items = ORDER.map(id => shuffle(G.drill.filter(x => x.a === id && !x.game))[0] || G.drill.find(x => x.a === id));
  const seen = S.done['plan-start'];
  return { title: 'Đoán trước khi học', body: [h('h1', {}, 'Đoán trước khi học'), p('Chín tình huống, mỗi tình huống ứng với một pattern. Bạn chưa học nên sai là bình thường: đoán rồi đọc lời giải thích, não sẽ biết cần chú ý điều gì khi học thật.', 'lead'),
    h('details', { cls: 'reveal', open: !seen }, h('summary', {}, 'Cách học trong 6 giờ này'), bullets(['Trước khi bấm xem đáp án, luôn tự nói ra miệng một câu trả lời.', 'Mỗi pattern có một ô “giảng lại cho người khác”. Chỗ nào nói vấp là chỗ chưa hiểu.', 'Khi mục Ôn tập báo có câu đến hạn, làm xong chúng rồi mới học tiếp.', 'Trộn các pattern khi ôn. Khó hơn, nhưng giống lúc thi thật.', 'Nghỉ đúng giờ. Ba lần nghỉ 10 phút đã nằm trong lộ trình.'])),
    session(shuffle(items), { onEnd: () => { for (const x of items) if (S.items[x.id]) S.items[x.id].due = now() + 75 * 60000; S.done['plan-start'] = now(); save(); }, onExit: ['Vào pattern đầu tiên', () => location.hash = hrefOf(ORDER[0])] })] };
}

// --- ôn tập ---
function pageReview() {
  const items = S.items, due = Scheduler.queue(items, now(), patternOf, 12), body = h('div');
  const mark = () => { const x = G.plan.find(y => planShare(y) < 1 && (y.kind === 'review' || y.kind === 'rest')); const first = G.plan.find(y => planShare(y) < 1); if (x && x === first && x.kind === 'review') { S.done['plan-' + x.id] = now(); save(); } };
  const start = ids => body.replaceChildren(session(ids.map(id => Object.assign(ITEM[id], { showPattern: true })), { onEnd: mark, onExit: ['Xem còn câu nào đến hạn', () => render()] }));
  const seen = Object.keys(items), total = dueCount(), nx = Scheduler.nextDue(items);
  const early = () => start(Scheduler.queue(items, now(), patternOf, 10, true));
  if (due.length) body.append(p(`Có **${total} câu** đến hạn. Câu yếu đi trước, và hai câu liền nhau thuộc hai pattern khác nhau.`, 'lead'), btn(`Ôn ${due.length} câu`, () => start(due), 'primary large'));
  else if (seen.length) body.append(p(nx ? `Chưa có câu nào đến hạn. Câu gần nhất sẽ quay lại sau ${Math.max(1, Math.ceil((nx - now()) / 60000))} phút.` : 'Bạn đã trả lời vững mọi câu từng làm.', 'lead'), nx ? btn('Ôn trước 10 câu yếu nhất', early) : '');
  else body.append(p('Chưa có gì để ôn. Làm thẻ, trắc nghiệm hoặc câu vấn đáp của một pattern, câu nào sai sẽ tự xuất hiện ở đây.', 'lead'), h('a', { cls: 'btn primary', href: '#lo-trinh' }, 'Về lộ trình'));
  const mins = Scheduler.STEPS;
  return { title: 'Ôn tập', body: [h('h1', {}, 'Ôn tập'), body, h('details', { cls: 'reveal' }, h('summary', {}, 'Lịch ôn hoạt động thế nào?'), p(`Sai thì câu quay lại sau ${mins[0]} phút. Mỗi lần đúng, khoảng nghỉ dài ra: ${mins.slice(1).join(', ')} phút. Đúng ngay lần đầu thì ${mins[2]} phút sau mới hỏi lại.`))] };
}

// --- so sánh ---
function pageCompare() {
  const pick = [ORDER[0], 'state'], out = h('div', { cls: 'versusbox', 'aria-live': 'polite' });
  const sel = k => h('select', { 'aria-label': k ? 'Pattern thứ hai' : 'Pattern thứ nhất', onchange: e => { pick[k] = e.target.value; draw(); } }, ORDER.map(id => h('option', { value: id, selected: id === pick[k] }, PATTERN[id].name)));
  function draw() {
    const [a, b] = pick;
    if (a === b) { out.replaceChildren(p('Chọn hai pattern khác nhau.', 'soft')); return; }
    const c = pairOf(a, b), [ra, rb] = [a, b].map(id => G.matrix.find(m => m.id === id)), g = G.compare.game;
    if (c) out.replaceChildren(...comparison(c));
    else out.replaceChildren(p('Hai pattern này ít khi bị nhầm. Nếu bị hỏi, bạn dựa vào bảng sau để trả lời.'),
      vsTable(PATTERN[a].name, PATTERN[b].name, [['Dùng khi nào', ra.sign, rb.sign], ['Cách làm', ra.move, rb.move], ['Nhận ra nhờ đâu', ra.key, rb.key], ['Trong game', g[a], g[b]]]));
  }
  const s1 = sel(0), s2 = sel(1); s2.value = 'state'; draw();
  const drill = h('div', {}, btn('Bắt đầu 10 tình huống', () => drill.replaceChildren(session(shuffle(G.drill).slice(0, 10), { onEnd: () => { S.done['plan-compare'] = now(); save(); }, onExit: ['Sang thi thử', () => location.hash = '#thi-thu'] })), 'primary'));
  return { title: 'So sánh', body: [h('h1', {}, 'Phân biệt 9 pattern'), h('section', {}, h('h2', {}, 'Đặt hai pattern cạnh nhau'), p('Những cặp hay bị hỏi nhất:'), h('div', { cls: 'chips pairs' }, G.pairs.map(([a, b]) => btn(`${PATTERN[a].name} và ${PATTERN[b].name}`, () => { pick[0] = s1.value = a; pick[1] = s2.value = b; draw(); }, 'small'))), h('div', { cls: 'row' }, s1, h('span', { cls: 'soft' }, 'và'), s2), out),
    h('section', {}, h('h2', {}, 'Đọc tình huống, gọi tên pattern'), p('Các tình huống được trộn, và lựa chọn sai là những pattern dễ lẫn nhất.'), drill),
    h('section', {}, h('h2', {}, 'Bảng tổng hợp'), h('div', { cls: 'tablewrap', tabindex: 0 }, h('table', { cls: 'matrix' }, h('thead', {}, h('tr', {}, ['Pattern', 'Dùng khi nào', 'Cách làm', 'Nhận ra nhờ đâu', 'Trong game', 'Mức độ'].map(t => h('th', {}, t)))), h('tbody', {}, G.matrix.map(m => h('tr', {}, h('th', {}, h('a', { href: hrefOf(m.id) }, PATTERN[m.id].name), h('small', {}, PATTERN[m.id].group)), h('td', {}, span(m.sign)), h('td', {}, span(m.move)), h('td', {}, span(m.key)), h('td', {}, span(m.game)), h('td', {}, PATTERN[m.id].level))))))),
    h('section', {}, h('h2', {}, 'Câu hỏi chung hay gặp'), p('Những câu không thuộc riêng pattern nào: phân nhóm, mức độ áp dụng, vì sao không có Singleton…'), scopedLazy(G.viva)), trapList()] };
}
function scopedLazy(list) { const box = h('div', {}, btn(`Luyện ${list.length} câu`, () => box.replaceChildren(scoped(list, 'câu', core => session(core, {}))))); return box; }
const trapList = () => h('section', {}, h('h2', {}, 'Chỗ các tài liệu nói khác nhau'), p('Hội đồng có thể mở repo hoặc báo cáo ngay trước mặt bạn. Còn thời gian thì đọc trước để không bị bất ngờ.'), more(`Mở ${G.traps.length} chỗ lệch nhau (không bắt buộc)`, h('dl', { cls: 'traps' }, G.traps.map(t => [h('dt', {}, span(t.t)), h('dd', {}, span(t.d), ' ', h('a', { href: hrefOf(t.p, 4, 7) }, 'Xem ' + PATTERN[t.p].name))]))));

// --- thi thử ---
function makeExam(size) {
  // Giống cách thầy cô hỏi: vì sao, ở đâu, khác gì là chính; chỉ một câu tình huống, chọn câu không phải đọc code.
  const kinds = size === 'full' ? shuffle(['la-gi', 'vi-sao', 'vi-sao', 'o-dau', 'o-dau', 'khac', 'khac', 'bay', 'tinh-huong']) : shuffle(['vi-sao', 'o-dau', 'khac', 'bay']);
  const ids = size === 'full' ? shuffle(ORDER) : ORDER.slice().sort((a, b) => (masteryOf(a).all === 0) - (masteryOf(b).all === 0) || masteryOf(a).all - masteryOf(b).all).slice(0, 4);
  const qs = ids.map((id, k) => { const v = PATTERN[id].viva; return (v.find(x => x.kind === kinds[k]) || v.find(x => x.level === kinds[k] && !x.kind && !x.s) || v.find(x => x.kind === 'bay')).id; });
  if (size === 'full') qs.splice(4, 0, shuffle(G.viva)[0].id);
  return { size, at: 0, from: now(), qs: qs.map(id => ({ id, a: '', f: -1, fa: '' })) };
}
function pageExam() {
  const box = h('div');
  function intro() {
    const last = S.exams[S.exams.length - 1];
    box.replaceChildren(p('Hội đồng hỏi, bạn trả lời, rồi bị hỏi xoáy vào đúng chỗ còn thiếu. Điểm chỉ hiện ở cuối, giống thi thật. Nói thành tiếng, không mở trang khác.', 'lead'),
      h('div', { cls: 'examchoices' }, h('button', { type: 'button', cls: 'choice', onclick: () => begin('full') }, h('b', {}, 'Toàn bộ'), h('span', {}, '10 câu, khoảng 30 phút. Mỗi pattern một câu, thêm một câu chung.')), h('button', { type: 'button', cls: 'choice', onclick: () => begin('short') }, h('b', {}, 'Nhanh'), h('span', {}, '4 câu, khoảng 12 phút. Ưu tiên pattern đã học mà bạn còn yếu.'))),
      last ? h('section', {}, h('h2', {}, 'Lần thi gần nhất'), examReport(last)) : '');
  }
  function begin(size) { S.draft = makeExam(size); save(); ask(); }
  let tick = 0;
  function ask() {
    const ex = S.draft, q = ex.qs[ex.at];
    if (!q) return finish();
    const item = ITEM[q.id], sn = snippetOf(item), follow = q.f >= 0 ? item.follow[q.f] : null;
    const began = now(), clockEl = h('span', { cls: 'num' }), ans = answerBox(follow ? 'Trả lời câu hỏi thêm' : 'Câu trả lời của bạn', follow ? 4 : 7);
    clearInterval(tick); const show = () => { if (!clockEl.isConnected && tick) { clearInterval(tick); return; } const t = now() - began; clockEl.textContent = clock(t); clockEl.classList.toggle('bad', t > (follow ? 60000 : 150000)); };
    const done = skip => {
      ans.end(); const text = skip ? '' : ans.ta.value.trim();
      if (!skip && !text) { ans.ta.focus(); toast('Bạn chưa trả lời. Không biết thì bấm “Em xin qua câu này”.'); return; }
      if (follow) { q.fa = text; ex.at++; } else { q.a = text; const f = text ? pickFollow(item, Grader.grade(item, text)) : null; if (f) q.f = item.follow.indexOf(f); else ex.at++; }
      save(); ask(); window.scrollTo({ top: 0 });
    };
    box.replaceChildren(h('div', { cls: 'exam' }, h('div', { cls: 'examhead' }, h('div', { cls: 'prog' }, ex.qs.map((_, k) => h('i', { cls: k < ex.at ? 'did' : k === ex.at ? 'now' : '' })), h('span', { cls: 'soft num' }, `${ex.at + 1}/${ex.qs.length}`)), h('span', { cls: 'soft' }, 'Câu này: ', clockEl)),
      follow && h('div', { cls: 'said' }, p(item.q, 'soft'), h('blockquote', {}, q.a)),
      h('div', { cls: 'meta' }, h('span', { cls: 'tag' }, follow ? 'Hỏi tiếp' : KINDS[item.kind] || LEVELS[item.level]), speakBtn(follow ? follow.q : item.q)), p(follow ? follow.q : item.q, 'question big'), !follow && askedCode(item, sn), ans.el,
      h('div', { cls: 'row' }, btn('Em trả lời xong', () => done(false), 'primary'), btn('Em xin qua câu này', () => done(true)), h('span', { cls: 'grow' }), quit())));
    show(); tick = setInterval(show, 1000); ans.ta.focus({ preventScroll: true });
  }
  function quit() { const b = btn('Dừng thi', () => { if (b.dataset.sure) { S.draft = null; save(); intro(); } else { b.dataset.sure = 1; b.textContent = 'Bấm lần nữa để bỏ bài thi'; } }, 'quiet'); return b; }
  function finish() {
    const ex = S.draft; clearInterval(tick);
    const rows = ex.qs.map(q => {
      const item = ITEM[q.id], r = Grader.grade(item, q.a), f = q.f >= 0 ? Grader.grade(item.follow[q.f], q.fa) : null;
      const score = Math.round((f ? r.score * 0.75 + f.score * 0.25 : r.score) * 10) / 10;
      recordViva(q.id, r.score, missingOf(r));
      return { id: q.id, a: q.a, f: q.f, fa: q.fa, main: r.score, extra: f && f.score, score, missing: missingOf(r), wrong: r.wrong.map(w => w.fix) };
    });
    const res = { at: now(), size: ex.size, took: now() - ex.from, rows, total: Math.round(rows.reduce((a, x) => a + x.score, 0) / rows.length * 10) / 10, by: 'rubric' };
    S.exams.push(res); S.exams = S.exams.slice(-6); S.draft = null; if (res.size === 'full') S.done['plan-exam'] = now(); save();
    box.replaceChildren(examReport(res), h('div', { cls: 'row' }, h('a', { cls: 'btn primary', href: '#tien-do' }, 'Vá lỗ hổng'), btn('Thi lại', intro)));
  }
  if (S.draft && S.draft.qs?.every(q => ITEM[q.id])) box.append(p(`Bạn đang thi dở ở câu ${S.draft.at + 1} trên ${S.draft.qs.length}.`, 'lead'), h('div', { cls: 'row' }, btn('Thi tiếp', ask, 'primary'), btn('Bỏ bài này', () => { S.draft = null; save(); intro(); })));
  else intro();
  return { title: 'Thi thử', body: [h('h1', {}, 'Thi thử vấn đáp'), box] };
}
function examReport(res) {
  const root = h('div', { cls: 'report' });
  const band = v => v >= 8 ? 'Mức giỏi: nắm vững và bảo vệ được thiết kế.' : v >= 7 ? 'Mức khá: đúng bản chất, còn hổng vài ý.' : v >= 5 ? 'Mức trung bình: nhớ khái niệm nhưng chưa nối được với đồ án.' : 'Chưa đạt. Học lại các pattern dưới 5 điểm trước, rồi thi lại bản nhanh.';
  function draw() {
    const ai = btn('Nhờ Claude chấm lại cả bài', async () => {
      ai.disabled = true;
      try {
        for (let k = 0; k < res.rows.length; k++) {
          const x = res.rows[k]; if (!x.a) continue;
          ai.textContent = `Claude đang đọc câu ${k + 1}/${res.rows.length}…`;
          const r = await askClaude(ITEM[x.id], x.a, PATTERN[ITEM[x.id].pattern]?.name || 'câu hỏi chung');
          x.main = r.score; x.missing = missingOf(r); x.wrong = r.wrong.map(w => w.fix); x.note = r.comment; x.score = Math.round((x.extra != null ? r.score * 0.75 + x.extra * 0.25 : r.score) * 10) / 10;
          recordViva(x.id, r.score, x.missing, true);
        }
        res.by = 'claude'; res.total = Math.round(res.rows.reduce((a, x) => a + x.score, 0) / res.rows.length * 10) / 10; save(); draw();
      } catch (e) { ai.disabled = false; ai.textContent = 'Nhờ Claude chấm lại cả bài'; if (e?.code === 'not_granted' || e?.code === 'unavailable') ai.hidden = true; toast(e?.code === 'rate_limited' ? 'Claude đang bận, thử lại sau một phút.' : 'Chưa nhờ được Claude. Điểm hiện tại vẫn giữ nguyên.'); }
    }, 'small');
    ai.hidden = true; if (res.by !== 'claude') capability('sample').then(x => { if (x) ai.hidden = false; });
    const weak = [...new Set(res.rows.filter(x => x.score < 7).map(x => ITEM[x.id].pattern))].filter(id => PATTERN[id]);
    root.replaceChildren(h('div', { cls: 'scorehead' }, h('strong', { cls: 'score big ' + scoreTone(res.total) }, String(res.total), h('small', {}, '/10')), h('div', {}, p(band(res.total)), p(`${res.rows.length} câu trong ${Math.max(1, minutes(res.took))} phút. ${res.by === 'claude' ? 'Claude chấm phần trả lời chính, máy chấm câu hỏi thêm.' : 'Máy chấm theo từ khóa: mở từng câu để tự đối chiếu với câu mẫu.'}`, 'soft'), ai)),
      weak.length ? h('p', {}, 'Nên học lại: ', weak.map((id, k) => [k ? ', ' : '', h('a', { href: hrefOf(id, 1, 5) }, PATTERN[id].name)])) : '',
      h('div', { cls: 'examrows' }, res.rows.map(x => { const it = ITEM[x.id]; return h('details', {}, h('summary', {}, h('strong', { cls: 'num ' + scoreTone(x.score) }, String(x.score)), h('span', {}, h('b', {}, PATTERN[it.pattern]?.name || 'Câu hỏi chung'), h('span', { cls: 'soft' }, x.missing.length ? 'Thiếu: ' + plain(x.missing.join('; ')) : 'Đủ ý'))),
        p(it.q, 'question'), h('h4', {}, 'Bạn trả lời'), h('blockquote', {}, x.a || 'Bỏ qua câu này.'), x.wrong.map(w => h('div', { cls: 'wrongfix' }, h('strong', {}, 'Chỗ hiểu sai: '), span(w))), x.note && h('p', {}, h('strong', {}, 'Nhận xét của Claude: '), x.note), h('h4', {}, 'Câu trả lời mẫu'), p(it.model),
        x.f >= 0 && it.follow[x.f] ? [h('h4', {}, `Hỏi tiếp (${x.extra}/10)`), p(it.follow[x.f].q, 'question'), h('blockquote', {}, x.fa || 'Bỏ qua câu này.'), p(it.follow[x.f].model)] : ''); })));
  }
  draw();
  return root;
}

// --- cheat sheet ---
function pageCheat() {
  return { title: 'Cheat sheet', body: [h('h1', {}, 'Cheat sheet'), h('section', { cls: 'frame60' }, h('h2', {}, 'Khung trả lời một phút'), h('ol', { cls: 'list num' }, ['**Vấn đề** là gì, nói bằng một tình huống trong game.', '**Ý tưởng** của pattern trong một câu.', '**Vai trò**: class nào của game đóng vai nào, ai giữ hoặc gọi ai.', '**Được gì** so với không dùng, chỉ ra đúng chỗ code.', '**Hạn chế**: tự nói mức độ áp dụng và phần còn thiếu.'].map(t => h('li', {}, span(t)))), p('Năm pattern áp dụng đầy đủ: Strategy, Template Method, Observer, Mediator, Facade. Ba biến thể: State, Memento, Builder. Một phần: Command.', 'note')),
    h('div', { cls: 'cheats' }, DATA.patterns.map(cheatCard))] };
}

// --- tiến độ ---
function pageProgress() {
  const all = ORDER.map(id => [id, masteryOf(id)]), avg = all.reduce((a, [, m]) => a + m.all, 0) / ORDER.length, pc = pace();
  const gaps = [];
  for (const [id, v] of Object.entries(S.viva)) if (v.last < 8 && ITEM[id]) for (const t of v.missing) gaps.push({ id: ITEM[id].pattern, t, k: v.last, q: ITEM[id].q, href: PATTERN[ITEM[id].pattern] ? hrefOf(ITEM[id].pattern, ...({ 'la-gi': [1, 3], 'vi-sao': [2, 3], 'o-dau': [2, 1], khac: [1, 5], bay: [2, 3] }[ITEM[id].kind] || (ITEM[id].level === 'co-ban' ? [1, 3] : [4, 6]))) : '#so-sanh' });
  for (const [id, x] of Object.entries(S.items)) if (ITEM[id]?.type === 'quiz' && x.last < 0.5) gaps.push({ id: ITEM[id].pattern, t: ITEM[id].q, k: 0, quiz: true, href: PATTERN[ITEM[id].pattern] ? hrefOf(ITEM[id].pattern, ...(ITEM[id].s ? [4, 6] : ITEM[id].stage === 2 ? [2, 3] : [1, 4])) : ITEM[id].lesson ? '#nen-tang-' + ITEM[id].lesson : '#so-sanh' });
  gaps.sort((a, b) => a.k - b.k);
  const by = ORDER.concat('base', 'general').map(id => [id, gaps.filter(g => g.id === id)]).filter(([, g]) => g.length);
  const tried = id => ['cards', 'quiz', 'viva'].some(k => PATTERN[id][k].some(x => S.items[x.id]));
  const untouched = ORDER.filter(id => !tried(id)).map(id => PATTERN[id].name);
  const reset = btn('Xóa toàn bộ tiến độ', () => { if (!reset.dataset.sure) { reset.dataset.sure = 1; reset.textContent = 'Bấm lần nữa để xóa hẳn'; return; } const th = S.theme; S = FRESH(); S.theme = th; save(); location.hash = '#lo-trinh'; render(); }, 'quiet');
  return { title: 'Tiến độ', body: [h('h1', {}, 'Tiến độ và lỗ hổng'),
    p(`Nắm vững trung bình **${pct(avg)}**. Đã học ${Math.round(pc.spent)} phút, còn ${Math.max(0, 360 - Math.round(pc.spent))} phút theo đồng hồ.`, 'lead'),
    h('div', { cls: 'tablewrap' }, h('table', { cls: 'mastery' }, h('thead', {}, h('tr', {}, h('th', {}, 'Pattern'), h('th', {}, 'Nắm vững'), h('th', { cls: 'n' }, 'Thẻ'), h('th', { cls: 'n' }, 'Trắc nghiệm'), h('th', { cls: 'n' }, 'Vấn đáp'), h('th', {}, ''))), h('tbody', {}, all.map(([id, m]) => h('tr', {}, h('th', {}, h('a', { href: nextStepOf(id) }, PATTERN[id].name)), h('td', {}, cells(m.all)), h('td', { cls: 'n num' }, pct(m.cards)), h('td', { cls: 'n num' }, pct(m.quiz)), h('td', { cls: 'n num' }, pct(m.viva)), h('td', { cls: 'soft' }, m.all === 0 && tried(id) ? 'còn yếu' : Scheduler.label(m.all))))))),
    p('Vấn đáp chiếm một nửa số điểm nắm vững, trắc nghiệm 30%, thẻ nhớ 20%. Câu chưa làm tính là 0.', 'soft small'),
    h('h2', {}, 'Ý còn thiếu'), by.length ? by.map(([id, g]) => h('section', { cls: 'gap' }, h('h3', {}, PATTERN[id]?.name || (id === 'base' ? 'Nền tảng' : 'Câu hỏi chung')), h('ul', { cls: 'list' }, g.slice(0, 8).map((x, k, a) => h('li', {}, h('a', { href: x.href }, span(x.t)), x.quiz ? h('small', {}, 'trắc nghiệm trả lời sai') : a[k + 1]?.q === x.q ? '' : h('small', {}, 'thiếu khi trả lời: ' + plain(x.q))))), g.length > 8 && p(`Còn ${g.length - 8} ý nữa.`, 'soft'))) : p(Object.keys(S.items).length ? 'Không có ý nào đang thiếu trong những câu bạn đã làm.' : 'Trả lời vài câu, trang này sẽ chỉ ra đúng ý bạn còn thiếu.', 'soft'),
    untouched.length ? p(`Chưa luyện: ${untouched.join(', ')}.`, 'soft') : '',
    h('div', { cls: 'row end' }, planShare(G.plan[G.plan.length - 1]) < 1 && by.length ? '' : '', reset), storageOk ? '' : p('Trình duyệt này không cho lưu dữ liệu, nên tiến độ sẽ mất khi đóng trang.', 'bad')] };
}

// --- nguồn ---
function pageSources() {
  const files = new Map(); for (const d of DATA.patterns) for (const sn of Object.values(d.snippets)) if (!files.has(sn.file)) files.set(sn.file, [sn, d.name]);
  return { title: 'Nguồn', body: [h('h1', {}, 'Nguồn và độ tin cậy'),
    h('dl', { cls: 'principles' }, h('dt', {}, 'Mã nguồn game'), h('dd', {}, 'Mọi đoạn code trong trang được trích tự động từ repo tại commit ', h('a', { href: `${DATA.repo}/tree/${DATA.commit}`, target: '_blank', rel: 'noopener' }, DATA.commit.slice(0, 8)), '. Tên class, tên hàm và số dòng được máy đối chiếu mỗi lần dựng trang.'),
      h('dt', {}, 'Báo cáo đồ án'), h('dd', {}, `Chương 7, viết theo commit ${DATA.reportCommit}. Code đã thay đổi sau đó; chỗ lệch được ghi ở tab Đào sâu của từng pattern và gom lại bên dưới.`),
      h('dt', {}, 'Giáo trình'), h('dd', {}, 'Head First Design Patterns, ấn bản đầu. Nội dung được diễn giải lại kèm số trang in; trang trong file PDF bằng số trang in cộng 38. Mediator, Memento và Builder chỉ có trong phụ lục.')),
    h('section', {}, h('h2', {}, 'Phần không lấy từ nguồn'), bullets(['Ví dụ đời thường và code Java ở chặng “Hiểu bản chất” là tự viết để minh họa.', 'Code ghi “phác họa” cho thấy cách làm khi không dùng pattern, không có trong game.', 'Mô phỏng rút gọn luồng thật: tên hàm và thứ tự gọi đúng với code, còn số liệu là ví dụ. Bản rớt gói là giả định; game chạy trên WebSocket nên gói thường không mất mà chỉ đến muộn.', 'Vài lý do thiết kế là suy luận từ code vì tài liệu của nhóm không ghi. Những chỗ đó có nói rõ trong bài.'])),
    h('section', {}, h('h2', {}, 'Báo cáo và code hiện tại lệch nhau'), DATA.patterns.map(d => d.stage2.drift?.length ? h('details', { cls: 'reveal' }, h('summary', {}, `${d.name} (${d.stage2.drift.length})`), bullets(d.stage2.drift.map(x => x.t))) : '')), trapList(),
    h('section', {}, h('h2', {}, 'File đã trích'), h('ul', { cls: 'files' }, [...files].map(([f, [sn, n]]) => h('li', {}, h('a', { href: `${DATA.repo}/blob/${DATA.commit}/${f}`, target: '_blank', rel: 'noopener' }, f), h('span', { cls: 'soft' }, ' ' + n)))))] };
}
