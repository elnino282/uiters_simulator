// Sơ đồ lớp vẽ từ dữ liệu: bấm nút hoặc đường nối để đọc giải thích; chế độ tự kiểm tra giấu vai trò.
const UML_KIND = { interface: '«interface»', abstract: '«abstract»', enum: '«enum»', data: '«data»', class: '' };
const EDGE_WORD = { inherit: 'kế thừa', realize: 'cài đặt', assoc: 'liên kết', depend: 'phụ thuộc', aggregate: 'giữ (aggregation)', compose: 'sở hữu (composition)' };

function umlLayout(u) {
  const W = 196, GX = 34, GY = 58, PAD = 14;
  const cols = [...new Set(u.nodes.map(n => n.x))].sort((a, b) => a - b), rows = [...new Set(u.nodes.map(n => n.y))].sort((a, b) => a - b);
  const maxX = Math.max(...cols), hOf = n => 50 + (n.members?.length ? 12 + n.members.length * 18 : 0) + 6;
  const rowH = {}; let y = PAD; const rowY = {};
  for (const r of rows) { rowH[r] = Math.max(...u.nodes.filter(n => n.y === r).map(hOf)); rowY[r] = y; y += rowH[r] + GY; }
  // Cột không có nút nào chỉ chiếm nửa bề rộng.
  // Khe giữa hai cột nới ra vừa nhãn của đường nối đi ngang qua nó.
  const at = Object.fromEntries(u.nodes.map(n => [n.id, n])), gap = {};
  for (const e of u.edges) {
    const [l, r] = [at[e.from], at[e.to]].sort((p, q) => p.x - q.x), next = cols[cols.indexOf(l.x) + 1];
    if (l.y === r.y && r.x === next) gap[l.x] = Math.max(gap[l.x] || 0, (e.label ? e.label.length * 7 + 10 : 0) + 44 - (r.x - l.x - 1) * (W + GX) * 0.45);
  }
  const colX = {}; let x = PAD;
  for (let c = 0; c <= maxX; c++) { colX[c] = x; x += cols.includes(c) ? W + (c === maxX ? GX : Math.max(GX, gap[c] || 0)) : (W + GX) * 0.45; }
  const box = {};
  for (const n of u.nodes) { const bh = hOf(n); box[n.id] = { x: colX[n.x], y: rowY[n.y] + (rowH[n.y] - bh) / 2, w: W, h: bh, row: n.y }; }
  return { box, width: x - GX + PAD, height: y - GY + PAD };
}

function drawUml(u, opts = {}) {
  const { box, width, height } = umlLayout(u);
  const uid = 'u' + (drawUml.n = (drawUml.n || 0) + 1);
  const defs = s('defs', {},
    s('marker', { id: uid + 'tri', viewBox: '0 0 14 14', refX: 13, refY: 7, markerWidth: 14, markerHeight: 14, orient: 'auto-start-reverse', markerUnits: 'userSpaceOnUse' }, s('path', { d: 'M1 1L13 7L1 13z', cls: 'mk-hollow' })),
    s('marker', { id: uid + 'arr', viewBox: '0 0 12 12', refX: 11, refY: 6, markerWidth: 12, markerHeight: 12, orient: 'auto-start-reverse', markerUnits: 'userSpaceOnUse' }, s('path', { d: 'M1 1L11 6L1 11', cls: 'mk-open' })),
    s('marker', { id: uid + 'dia', viewBox: '0 0 18 12', refX: 1, refY: 6, markerWidth: 18, markerHeight: 12, orient: 'auto', markerUnits: 'userSpaceOnUse' }, s('path', { d: 'M1 6L9 1L17 6L9 11z', cls: 'mk-hollow' })),
    s('marker', { id: uid + 'diaf', viewBox: '0 0 18 12', refX: 1, refY: 6, markerWidth: 18, markerHeight: 12, orient: 'auto', markerUnits: 'userSpaceOnUse' }, s('path', { d: 'M1 6L9 1L17 6L9 11z', cls: 'mk-fill' })));
  const svg = s('svg', { viewBox: `0 0 ${width} ${height}`, width, height, cls: 'uml', role: 'group', 'aria-label': 'Sơ đồ lớp' }, defs);
  const info = h('div', { cls: 'info', 'aria-live': 'polite' });
  const picks = [];
  const select = (el, title, tip) => { picks.forEach(x => x.classList.remove('sel')); el.classList.add('sel'); info.replaceChildren(h('strong', {}, title), p(tip)); };

  const pairs = {};
  for (const e of u.edges) (pairs[[e.from, e.to].sort().join('|')] ||= []).push(e);
  // Đích của các mũi tên vào cùng một cạnh được trải đều để không chồng lên nhau.
  for (const e of u.edges) {
    const A = box[e.from], B = box[e.to], same = pairs[[e.from, e.to].sort().join('|')], off = (same.indexOf(e) - (same.length - 1) / 2) * 26;
    const tree = (e.kind === 'inherit' || e.kind === 'realize') && A.row === B.row + 1 && same.length === 1;
    let d, lx, ly;
    if (tree) {
      const ax = A.x + A.w / 2, bx = B.x + B.w / 2, by = B.y + B.h, my = by + 32;
      d = `M${ax} ${A.y}V${my}H${bx}V${by}`; lx = (ax + bx) / 2; ly = my;
    } else {
      let [x1, y1, x2, y2] = [A.x + A.w / 2, A.y + A.h / 2, B.x + B.w / 2, B.y + B.h / 2];
      const len = Math.hypot(x2 - x1, y2 - y1), nx = -(y2 - y1) / len * off, ny = (x2 - x1) / len * off;
      const sign = e.from < e.to ? 1 : -1; // cặp hai chiều: lệch về hai phía
      x1 += nx * sign; x2 += nx * sign; y1 += ny * sign; y2 += ny * sign;
      const [p1x, p1y] = clip(A, x1, y1, x2, y2), [p2x, p2y] = clip(B, x2, y2, x1, y1);
      d = `M${p1x} ${p1y}L${p2x} ${p2y}`; lx = (p1x + p2x) / 2; ly = (p1y + p2y) / 2;
    }
    const mk = {};
    if (e.kind === 'inherit' || e.kind === 'realize') mk['marker-end'] = `url(#${uid}tri)`;
    if (['assoc', 'depend', 'aggregate', 'compose'].includes(e.kind)) mk['marker-end'] = `url(#${uid}arr)`;
    if (e.kind === 'aggregate') mk['marker-start'] = `url(#${uid}dia)`;
    if (e.kind === 'compose') mk['marker-start'] = `url(#${uid}diaf)`;
    const nameOf = id => u.nodes.find(n => n.id === id).name;
    const title = `${nameOf(e.from)} → ${nameOf(e.to)}: ${EDGE_WORD[e.kind]}`;
    const g = s('g', { cls: 'edge', tabindex: 0, role: 'button', 'aria-label': title },
      s('path', { d, cls: 'hit' }), s('path', { d, cls: 'line' + (e.kind === 'realize' || e.kind === 'depend' ? ' dash' : ''), ...mk }));
    if (e.label) {
      const w = e.label.length * 7 + 10;
      g.append(s('rect', { x: lx - w / 2, y: ly - 10, width: w, height: 19, cls: 'lblbg' }), s('text', { x: lx, y: ly + 4, 'text-anchor': 'middle', cls: 'lbl' }, e.label));
    }
    pick(g, () => select(g, title, e.tip));
    g.ends = [e.from, e.to]; svg.append(g);
  }
  const roleTexts = {};
  for (const n of u.nodes) {
    const b = box[n.id];
    const g = s('g', { cls: 'node k-' + n.kind, tabindex: 0, role: 'button', 'data-id': n.id, 'aria-label': `${n.name}, vai trò ${n.role}`, transform: `translate(${b.x} ${b.y})` },
      s('rect', { width: b.w, height: b.h, rx: 3 }));
    const role = roleTexts[n.id] = s('text', { x: b.w / 2, y: 19, 'text-anchor': 'middle', cls: 'role' }, n.role);
    g.append(role, s('text', { x: b.w / 2, y: 39, 'text-anchor': 'middle', cls: 'name' + (n.kind === 'abstract' || n.kind === 'interface' ? ' it' : ''), ...(n.name.length > 22 ? { textLength: b.w - 16, lengthAdjust: 'spacingAndGlyphs' } : {}) }, n.name));
    if (n.members?.length) {
      g.append(s('line', { x1: 0, x2: b.w, y1: 50, y2: 50 }));
      n.members.forEach((m, i) => g.append(s('text', { x: 10, y: 69 + i * 18, cls: 'mem', ...(m.length > 24 ? { textLength: b.w - 20, lengthAdjust: 'spacingAndGlyphs' } : {}) }, m)));
    }
    pick(g, () => quizMode ? choose(n, g) : select(g, n.name + (UML_KIND[n.kind] ? ' ' + UML_KIND[n.kind] : '') + ' · ' + n.role, n.tip));
    svg.append(g);
  }
  function pick(g, fn) { picks.push(g); g.addEventListener('click', fn); g.addEventListener('keydown', e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); fn(); } }); }

  // --- tự kiểm tra vai trò ---
  let quizMode = false, current = null, right = 0, tries = 0;
  const bar = h('div', { cls: 'umlbar' });
  function hint() { info.replaceChildren(p(quizMode ? 'Bấm vào từng class rồi chọn vai trò của nó.' : 'Bấm vào một class hoặc một đường nối để xem nó làm gì.', 'soft')); }
  function setMode(on) {
    quizMode = on; right = tries = 0; current = null;
    for (const n of u.nodes) { roleTexts[n.id].textContent = on ? '?' : n.role; svg.querySelector(`[data-id="${n.id}"]`).classList.remove('ok', 'no', 'sel'); }
    svg.classList.toggle('quiz', on);
    bar.replaceChildren(btn(on ? 'Xem lại vai trò' : 'Giấu vai trò, tự kiểm tra', () => setMode(!on), 'small'));
    hint();
  }
  const uniq = [...new Set(u.nodes.map(n => n.role))];
  function choose(n, g) {
    if (g.classList.contains('ok')) return;
    picks.forEach(x => x.classList.remove('sel')); g.classList.add('sel'); current = n;
    info.replaceChildren(h('strong', {}, `${n.name} đóng vai gì?`), h('div', { cls: 'chips' }, shuffle(uniq).map(r => btn(r, () => {
      tries++;
      const ok = r === current.role;
      g.classList.toggle('ok', ok); g.classList.toggle('no', !ok);
      if (!ok) { info.append(p(`Chưa đúng. ${current.tip}`, 'bad')); return; }
      roleTexts[n.id].textContent = n.role; right++;
      info.replaceChildren(h('strong', {}, `Đúng: ${n.role}`), p(n.tip));
      if (right === u.nodes.length) info.append(p(tries === right ? 'Bạn gọi đúng tất cả vai trò ngay lần đầu.' : `Xong. Bạn cần ${tries} lần chọn cho ${right} class.`, 'good'));
    }, 'small'))));
  }
  // --- hiện dần từng ô ---
  function grow() {
    const rank = n => { const i = (opts.order || []).indexOf(n.name); return i < 0 ? 99 : i; }, L = opts.order ? u.nodes.slice().sort((a, b) => rank(a) - rank(b)) : u.nodes;
    let k = 1; const seen = () => new Set(L.slice(0, k).map(n => n.id));
    const draw = () => {
      const on = seen(), n = L[k - 1]; svg.classList.add('growing');
      picks.forEach(g => { const ids = g.ends || [g.dataset.id]; g.classList.toggle('off', !ids.every(x => on.has(x))); g.classList.toggle('sel', g.dataset.id === n.id); });
      const links = u.edges.filter(e => (e.from === n.id || e.to === n.id) && on.has(e.from) && on.has(e.to) && e.tip);
      info.replaceChildren(h('strong', {}, `${n.name}, đóng vai ${n.role}`), p(n.tip), ...links.map(e => h('p', { cls: 'soft', html: md(`Mũi tên ${EDGE_WORD[e.kind]}: ${e.tip}`) }))); markTerms(info);
      bar.replaceChildren(k > 1 ? iconBtn('left', 'Ô trước', () => { k--; draw(); }) : '', k < u.nodes.length ? btn('Tiếp', () => { k++; draw(); }, 'primary small') : btn('Xong, xem cả sơ đồ', end, 'primary small'), h('span', { cls: 'soft num' }, `${k}/${u.nodes.length}`), k < u.nodes.length ? btn('Hiện hết', end, 'small quiet') : '');
      // Lần vẽ đầu chạy trước khi sơ đồ vào trang, nên chờ một khung hình rồi mới cuộn.
      requestAnimationFrame(() => { const sc = svg.parentElement, b = box[n.id]; if (sc && sc.scrollWidth > sc.clientWidth) sc.scrollTo({ left: b.x + b.w / 2 - sc.clientWidth / 2, behavior: reduced() ? 'auto' : 'smooth' }); });
    };
    const end = () => { svg.classList.remove('growing'); picks.forEach(g => g.classList.remove('off', 'sel')); setMode(false); };
    draw();
  }
  setMode(false);
  if (opts.grow) grow();
  return h('figure', { cls: 'fig wide' }, opts.title && h('figcaption', {}, opts.title), h('div', { cls: 'scroller', tabindex: -1 }, svg), h('div', { cls: 'umlfoot' }, info, bar), umlLegend(u));
}
function clip(b, x, y, tx, ty) {
  const dx = tx - x, dy = ty - y; let t = Infinity;
  if (dx) t = Math.min(t, ((dx > 0 ? b.x + b.w : b.x) - x) / dx);
  if (dy) t = Math.min(t, ((dy > 0 ? b.y + b.h : b.y) - y) / dy);
  return [x + dx * t, y + dy * t].map(v => Math.round(v * 10) / 10);
}
const ARROWS = { inherit: 'M1 8H26M26 2L36 8L26 14z', realize: 'M1 8h5m4 0h5m4 0h5M26 2L36 8L26 14z', assoc: 'M1 8H35M28 3L36 8L28 13', depend: 'M1 8h5m4 0h5m4 0h5m4 0h5M28 3L36 8L28 13', aggregate: 'M1 8L8 3L15 8L8 13zM15 8H36M29 3L36 8L29 13', compose: 'M15 8H36M29 3L36 8L29 13' };
const umlArrow = k => s('svg', { viewBox: '0 0 38 16', width: 38, height: 16, cls: 'arrow', role: 'img', 'aria-label': EDGE_WORD[k] }, k === 'compose' && s('path', { d: 'M1 8L8 3L15 8L8 13z', cls: 'mk-fill' }), s('path', { d: ARROWS[k], cls: 'lg' }));
const umlLegend = u => h('ul', { cls: 'legend' }, [...new Set(u.edges.map(e => e.kind))].map(k => h('li', {}, umlArrow(k), EDGE_WORD[k])));
