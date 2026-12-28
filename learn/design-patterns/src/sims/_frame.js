// Khung chung của các mô phỏng: việc cần làm, công tắc “không dùng / dùng pattern”, sân chơi, nhật ký lời gọi, điều cần quan sát.
const SIMS = {};
function mountSim(id) {
  const sim = SIMS[id], stage = h('div', { cls: 'simstage' }), note = h('div', { cls: 'simnote' }), list = h('ol', { cls: 'simlog', 'aria-live': 'polite', 'aria-label': 'Nhật ký lời gọi' });
  const log = (text, kind = '') => { const li = h('li', { cls: kind }, span(text)); list.append(li); while (list.children.length > 60) list.firstChild.remove(); list.scrollTop = list.scrollHeight; };
  log.clear = () => list.replaceChildren();
  let mode = 'after';
  const tabs = [['before', 'Không dùng pattern'], ['after', 'Như trong game']].map(([m, t]) => h('button', { type: 'button', cls: 'seg', 'aria-pressed': 'false', onclick: () => set(m) }, t));
  function set(m) {
    mode = m; tabs.forEach((b, i) => b.setAttribute('aria-pressed', String((i ? 'after' : 'before') === m)));
    log.clear(); stage.replaceChildren(); note.replaceChildren(p(sim.watch[m]), m === 'before' ? btn('So với bản trong game', () => set('after'), 'small') : '');
    const box = h('div', { cls: 'simbody ' + m }); stage.append(box);
    sim.build(m === 'after', box, log);
  }
  const root = h('section', { cls: 'sim', 'data-sim': id }, h('div', { cls: 'simtop' }, p(sim.task, 'task'), h('div', { cls: 'segs', role: 'group', 'aria-label': 'Cách cài đặt' }, tabs)),
    h('div', { cls: 'simgrid' }, stage, h('div', { cls: 'simside' }, h('h4', {}, 'Ai gọi ai'), list)), note);
  set('before');
  return root;
}
// Chạy lần lượt các bước; bước mới bấm sẽ hủy chuỗi cũ.
function runner(box) {
  let token = 0;
  return async (steps, gap = 620) => {
    const mine = ++token;
    for (const f of steps) {
      if (mine !== token || !box.isConnected) return false;
      f();
      await new Promise(r => setTimeout(r, reduced() ? gap * 0.6 : gap));
    }
    return mine === token;
  };
}
const flash = (el, cls = 'lit', ms = 900) => { if (!el) return; el.classList.remove(cls); void el.getBoundingClientRect(); el.classList.add(cls); clearTimeout(el['t' + cls]); el['t' + cls] = setTimeout(() => el.classList.remove(cls), ms); };
