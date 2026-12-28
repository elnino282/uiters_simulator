// Sơ đồ tuần tự chạy từng bước, kèm code thật của bước đó.
function drawSeq(q, snippets) {
  const n = q.actors.length, CW = n > 4 ? 168 : 190, HEAD = 46, RH = 44, W = CW * n, H = HEAD + 26 + q.steps.length * RH + 14;
  const X = Object.fromEntries(q.actors.map((a, i) => [a.id, CW * i + CW / 2]));
  const uid = 'q' + (drawSeq.n = (drawSeq.n || 0) + 1);
  const svg = s('svg', { viewBox: `0 0 ${W} ${H}`, width: W, height: H, cls: 'seq', role: 'img', 'aria-label': q.title },
    s('defs', {}, s('marker', { id: uid + 'a', viewBox: '0 0 10 10', refX: 9, refY: 5, markerWidth: 10, markerHeight: 10, orient: 'auto', markerUnits: 'userSpaceOnUse' }, s('path', { d: 'M0 0L10 5L0 10z', cls: 'mk-arrow' }))));
  const heads = {};
  for (const a of q.actors) {
    svg.append(s('line', { x1: X[a.id], x2: X[a.id], y1: HEAD, y2: H - 4, cls: 'life' }));
    svg.append(heads[a.id] = s('g', { cls: 'actor' }, s('rect', { x: X[a.id] - CW / 2 + 8, y: 6, width: CW - 16, height: HEAD - 12, rx: 3 }), s('text', { x: X[a.id], y: 28, 'text-anchor': 'middle', ...(a.name.length > 19 ? { textLength: CW - 28, lengthAdjust: 'spacingAndGlyphs' } : {}) }, a.name)));
  }
  const rows = q.steps.map((st, i) => {
    const y = HEAD + 40 + i * RH, x1 = X[st.from], x2 = X[st.to], self = st.from === st.to;
    const dir = x2 > x1 ? 1 : -1, flip = self && st.from === q.actors[n - 1].id;
    const d = self ? (flip ? `M${x1} ${y - 9}h-30v18h26` : `M${x1} ${y - 9}h30v18h-26`) : `M${x1 + 3 * dir} ${y}H${x2 - 3 * dir}`;
    const tx = self ? (flip ? x1 - 38 : x1 + 38) : (x1 + x2) / 2, anchor = self ? (flip ? 'end' : 'start') : 'middle';
    const g = s('g', { cls: 'msg' + (st.ret ? ' ret' : ''), onclick: () => go(i) }, s('path', { d, 'marker-end': `url(#${uid}a)`, pathLength: 1 }), s('text', { x: tx, y: self ? y + 4 : y - 7, 'text-anchor': anchor, cls: 'halo' }, st.msg));
    svg.append(g);
    return g;
  });
  let at = -1, timer = 0;
  const text = h('div', { cls: 'steptext', 'aria-live': 'polite' });
  const codeBox = h('div', { cls: 'stepcode' });
  const blocks = {};
  const prev = iconBtn('left', 'Bước trước', () => go(at - 1)), next = btn('Bước tiếp', () => go(at >= q.steps.length - 1 ? -1 : at + 1), 'primary small');
  const auto = iconBtn('play', 'Tự chạy', () => timer ? stop() : run());
  const count = h('span', { cls: 'soft num' });
  const hasCode = q.steps.some(st => st.code);
  function stop() { clearInterval(timer); timer = 0; auto.replaceChildren(icon('play')); auto.setAttribute('aria-label', 'Tự chạy'); }
  function run() { if (at >= q.steps.length - 1) go(-1); auto.replaceChildren(icon('pause')); auto.setAttribute('aria-label', 'Dừng'); go(at + 1); timer = setInterval(() => { if (!fig.isConnected) return stop(); go(at + 1); if (at >= q.steps.length - 1) stop(); }, 3400); }
  function go(i) {
    at = clamp(i, -1, q.steps.length - 1);
    rows.forEach((g, k) => { g.classList.toggle('past', k < at); g.classList.toggle('now', k === at); });
    const st = q.steps[at];
    for (const a of q.actors) heads[a.id].classList.toggle('on', !!st && (st.from === a.id || st.to === a.id));
    prev.disabled = at < 0; next.textContent = at < 0 ? 'Bắt đầu' : at >= q.steps.length - 1 ? 'Xem lại' : 'Bước tiếp';
    count.textContent = at < 0 ? `${q.steps.length} bước` : `${at + 1}/${q.steps.length}`;
    text.replaceChildren(st ? markTerms(p(st.text)) : p('Mỗi cột là một đối tượng, mũi tên là lời gọi, thời gian đi từ trên xuống. Trước mỗi lần bấm, thử đoán ai gọi ai. Nút tam giác tự chạy hết các bước.', 'soft'));
    if (hasCode) {
      if (st?.code) {
        const sn = snippets[st.code.s], b = blocks[st.code.s] ||= source(sn);
        codeBox.replaceChildren(b); b.mark(st.code.a, st.code.b);
      } else codeBox.replaceChildren(h('p', { cls: 'soft nocode' }, st ? 'Bước này không cần đọc code.' : 'Code thật của từng bước sẽ hiện ở đây.'));
    }
    if (st) {
      const box = svg.parentElement, k = svg.getBoundingClientRect().width / W || 1, mid = (X[st.from] + X[st.to]) / 2 * k;
      if (box && box.scrollWidth > box.clientWidth) box.scrollTo({ left: mid - box.clientWidth / 2, behavior: reduced() ? 'auto' : 'smooth' });
    }
  }
  const fig = h('figure', { cls: 'fig wide seqfig' + (hasCode ? ' coded' : '') }, h('figcaption', {}, q.title),
    h('div', { cls: 'scroller' }, svg), h('div', { cls: 'seqside' }, h('div', { cls: 'seqctl' }, prev, next, auto, count), text, hasCode && codeBox));
  go(-1);
  return fig;
}
