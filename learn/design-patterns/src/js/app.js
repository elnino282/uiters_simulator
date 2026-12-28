// Điều hướng, thanh trên, mục lục và khởi động.
const ROUTES = { 'lo-trinh': pageHome, 'dau-vao': pagePretest, 'on-tap': pageReview, 'so-sanh': pageCompare, 'thi-thu': pageExam, 'cheat-sheet': pageCheat, 'tien-do': pageProgress, 'thuat-ngu': pageTerms, nguon: pageSources };
const MENU = [['lo-trinh', 'Lộ trình'], ['on-tap', 'Ôn tập'], ['so-sanh', 'So sánh'], ['thi-thu', 'Thi thử'], ['cheat-sheet', 'Cheat sheet'], ['tien-do', 'Tiến độ'], ['thuat-ngu', 'Thuật ngữ'], ['nguon', 'Nguồn']];
const BLOCKS = [['Hành vi thay đổi', ['strategy', 'template-method', 'state']], ['Phối hợp đối tượng', ['observer', 'mediator', 'facade']], ['Yêu cầu, trạng thái, lắp ráp', ['command', 'memento', 'builder']]];
const main = document.getElementById('main'), rail = document.getElementById('rail'), top_ = document.getElementById('top');
let route = '';

function parse() {
  const raw = decodeURIComponent(location.hash.slice(1));
  if (ROUTES[raw]) return { name: raw, page: ROUTES[raw] };
  const b = raw.match(/^nen-tang(?:-(\d))?$/); if (b) return { name: 'nen-tang', page: () => pageBase(clamp(+b[1] || 1, 1, G.base.length)) };
  const m = raw.match(/^([a-z-]+?)(?:-(\d)-(\d))?$/);
  if (m && PATTERN[m[1]]) { const st = clamp(+m[2] || 1, 1, STAGES.length), i = clamp(+m[3] || 1, 1, STAGES[st - 1].steps.length); return { name: m[1], page: () => pagePattern(m[1], st, i) }; }
  return { name: 'lo-trinh', page: pageHome };
}
function render(keep) {
  closeTerm();
  const r = parse(), y = window.scrollY; route = r.name;
  const { title, body } = r.page();
  main.replaceChildren(...[body].flat(Infinity).filter(Boolean));
  document.title = `${title} · Vấn đáp 9 pattern`;
  main.querySelector('.stepnav')?.scrollTo({ left: main.querySelector('.stepnav [aria-current]').offsetLeft - 60 });
  drawRail(); document.body.classList.remove('open');
  window.scrollTo({ top: keep === true ? y : 0 });
}
function drawRail() {
  const link = (id, t, extra) => h('a', { href: '#' + id, 'aria-current': route === id || (id.replace(/-\d-\d$/, '') === route) ? 'page' : null }, h('span', {}, t), extra);
  const due = dueCount();
  rail.replaceChildren(h('div', { cls: 'group' }, link('lo-trinh', 'Lộ trình'), link('nen-tang', 'Nền tảng', cells(baseShare())), link('on-tap', 'Ôn tập', due ? h('b', { cls: 'badge', 'aria-label': `${due} câu đến hạn` }, due) : '')),
    ...BLOCKS.map(([t, ids]) => h('div', { cls: 'group' }, h('h2', {}, t), ids.map(id => { const at = S.step[id] || [1, 1], m = masteryOf(id).all; return link(`${id}-${at[0]}-${at[1]}`, PATTERN[id].name, cells(m)); }))),
    h('div', { cls: 'group' }, MENU.slice(2).map(([id, t]) => link(id, t))));
}
const timeEl = h('span', { cls: 'num' }), timeBtn = h('button', { type: 'button', cls: 'timer', onclick: () => { toggleTimer(); drawTop(); } }), dueEl = h('a', { cls: 'due', href: '#on-tap' });
function drawTop() {
  const left = 6 * 3600e3 - elapsed();
  timeBtn.replaceChildren(icon(S.since ? 'pause' : 'play', 16), h('span', {}, left > 0 ? 'Còn ' : 'Quá ', timeEl)); timeEl.textContent = clock(Math.abs(left));
  timeBtn.setAttribute('aria-label', `${S.since ? 'Tạm dừng' : 'Chạy'} đồng hồ. ${left > 0 ? 'Còn' : 'Quá'} ${Math.round(Math.abs(left) / 60000)} phút`); timeBtn.classList.toggle('on', !!S.since);
  const n = dueCount(); dueEl.hidden = !n; dueEl.textContent = `${n} câu cần ôn`;
}
const isDark = () => S.theme ? S.theme === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
const applyTheme = () => { if (S.theme) document.documentElement.dataset.theme = S.theme; };

function start(hot) {
  loadLocal();
  if (hot?.state) { const x = adopt(hot.state); if (x.rev > S.rev) S = x; }
  applyTheme();
  top_.append(h('button', { type: 'button', cls: 'ibtn menu', 'aria-label': 'Mở mục lục', onclick: () => document.body.classList.toggle('open') }, icon('menu')), h('a', { cls: 'brand', href: '#lo-trinh' }, 'Vấn đáp 9 pattern'), h('span', { cls: 'grow' }), dueEl, timeBtn,
    iconBtn('theme', 'Đổi nền sáng, tối', () => { S.theme = isDark() ? 'light' : 'dark'; applyTheme(); save(); }));
  window.addEventListener('hashchange', () => render());
  document.addEventListener('click', e => { if (document.body.classList.contains('open') && !e.target.closest('#rail, .menu')) document.body.classList.remove('open'); });
  document.addEventListener('keydown', e => { if (e.key === 'Escape') document.body.classList.remove('open'); });
  window.addEventListener('pagehide', () => { try { localStorage.setItem(KEY, JSON.stringify(S)); } catch {} });
  listeners.add(() => { drawTop(); drawRail(); });
  drawTop(); render();
  setInterval(drawTop, 1000);
  connectRemote(() => { applyTheme(); drawTop(); render(); });
}
window.claude?.hot?.snapshot?.(() => ({ state: S }));
if (window.claude?.hot?.ready) window.claude.hot.ready(start); else start(window.claude?.hot?.data);
