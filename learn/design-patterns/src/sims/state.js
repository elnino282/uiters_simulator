SIMS.state = {
  task: 'Đi lại bằng các nút mũi tên. Mở hội thoại, rồi thử mở thêm bản đồ và đóng nó lại. Nhân vật có đi được khi đang nói chuyện không?',
  watch: {
    before: 'Màn hình nào cũng tự sửa biến chung `can_move` (nhân vật có được đi không). Đóng bản đồ thì biến về `true`, dù hội thoại vẫn đang mở. Nhân vật bỏ đi giữa câu chuyện.',
    after: '`ModeController` giữ đúng một chế độ. Đang nói chuyện mà xin mở bản đồ thì bị từ chối. Đây là biến thể: chế độ chỉ là một cái tên trong `enum`, không có class cho từng trạng thái như State chuẩn.',
  },
  build(after, box, log) {
    const modes = [['DIALOGUE', 'Hội thoại'], ['MAP', 'Bản đồ'], ['MENU', 'Menu'], ['MINIGAME', 'Minigame']];
    let mode = 'EXPLORE', open = new Set(), canMove = true, x = 4, y = 2;
    const COLS = 10, ROWS = 5, grid = h('div', { cls: 'field' }), man = h('i', { cls: 'man cli' }), npc = h('i', { cls: 'man npc' }), veil = h('div', { cls: 'veil' });
    grid.append(npc, man, veil); npc.style.left = '55%'; npc.style.top = '50%';
    const flags = h('p', { cls: 'simout', role: 'status' }), row = h('div', { cls: 'row wrap' }), chart = s('svg', { viewBox: '0 20 520 160', cls: 'fsm', role: 'img', 'aria-label': 'Sơ đồ chế độ' });
    const name = m => modes.find(k => k[0] === m)[1], names = list => [...list].map(m => name(m).toLowerCase()).join(', ');
    const free = () => after ? mode === 'EXPLORE' : canMove;
    function move(dx, dy) {
      if (!free()) { flash(man, 'fail', 400); log(`Phím đi bị bỏ qua, vì ${names(after ? [mode] : open)} đang mở`); return; }
      x = clamp(x + dx, 0, COLS - 1); y = clamp(y + dy, 0, ROWS - 1); if (dx) man.style.setProperty('--f', dx);
      if (!after && open.size) { log(`Nhân vật đi trong khi ${names(open)} đang mở`, 'bad'); }
      paint();
    }
    function toggle(m) {
      if (after) {
        if (mode === m) { mode = 'EXPLORE'; log(`${name(m)} đóng, trả chế độ: release(${m}). Về EXPLORE, GameplayRoot mở khóa nhân vật`, 'good'); }
        else if (mode !== 'EXPLORE') log(`${name(m)} xin mở: request(${m}). Bị từ chối, vì ${names([mode])} đang mở`, 'bad');
        else { mode = m; log(`${name(m)} xin mở: request(${m}). Được, GameplayRoot khóa nhân vật`, 'good'); }
      } else if (open.has(m)) { open.delete(m); canMove = true; log(`${name(m)} đóng: can_move = true${open.size ? `, dù ${names(open)} đang mở` : ''}`, open.size ? 'bad' : ''); }
      else { open.add(m); canMove = false; log(`${name(m)} mở: can_move = false`); }
      paint();
    }
    function paint() {
      man.style.left = (x + 0.5) / COLS * 100 + '%'; man.style.top = (y + 0.5) / ROWS * 100 + '%';
      const shown = after ? (mode === 'EXPLORE' ? [] : [mode]) : [...open];
      veil.replaceChildren(...shown.map(m => h('span', {}, name(m)))); veil.classList.toggle('on', shown.length > 0);
      row.replaceChildren(...modes.map(([m, t]) => { const on = shown.includes(m); return btn((on ? 'Đóng ' : 'Mở ') + t.toLowerCase(), () => toggle(m), 'small' + (on ? ' on' : '')); }));
      flags.textContent = after ? `Chế độ: ${mode}` : `can_move = ${canMove}, đang mở: ${open.size ? names(open) : 'không có gì'}`;
      if (after) drawFsm();
    }
    function drawFsm() {
      chart.replaceChildren();
      const c = [260, 40], at = modes.map((_, i) => [65 + i * 130, 160]);
      modes.forEach(([m], i) => chart.append(s('line', { x1: c[0], y1: c[1] + 18, x2: at[i][0], y2: at[i][1] - 16, cls: mode === m ? 'lit' : '' })));
      const nd = ([a, b], t) => chart.append(s('g', { cls: 'nd' + (t === mode ? ' lit' : ''), transform: `translate(${a} ${b})` }, s('rect', { x: -48, y: -17, width: 96, height: 34, rx: 17 }), s('text', { y: 5, 'text-anchor': 'middle' }, t)));
      nd(c, 'EXPLORE'); modes.forEach(([m], i) => nd(at[i], m));
      chart.append(s('text', { x: 270, y: 108, 'text-anchor': 'middle', cls: 'cap halo' }, 'Mở thì đi xuống, đóng thì đi lên, không có đường ngang'));
    }
    const pad = h('div', { cls: 'dpad' }, [['left', -1, 0, 'Sang trái'], ['up', 0, -1, 'Lên'], ['down', 0, 1, 'Xuống'], ['right', 1, 0, 'Sang phải']].map(([k, dx, dy, t]) => h('button', { type: 'button', cls: 'ibtn ' + k, 'aria-label': t, onclick: () => move(dx, dy) }, icon('right'))));
    box.addEventListener('keydown', e => { const k = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key]; if (k) { e.preventDefault(); move(...k); } });
    add(box, [h('div', { cls: 'cols' }, h('div', {}, grid, pad), h('div', {}, h('div', {}, row), flags)), after && chart]);
    paint();
  },
};
