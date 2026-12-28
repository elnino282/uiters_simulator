SIMS.builder = {
  task: 'Dựng bản đồ trường. Bấm “Cây” trước tiên, xem có dựng được không. Rồi chuyển sang “Như trong game” và xem ai giữ thứ tự các bước.',
  watch: {
    before: 'Không ai giữ thứ tự, bạn phải tự nhớ. Hàng rào, đèn và cây thay chỗ cho các hình khối tạm, nên phải dựng hình tạm trước. Bấm sai thứ tự là bị chặn.',
    after: 'Bạn chỉ ra lệnh một lần, builder tự giữ thứ tự các bước. Class con `CampusPixelBuilder` gọi class cha `GateDemoBuilder` dựng phần chung, rồi làm thêm ba bước có dấu +. Đây là biến thể: không có interface Builder chung và không có Director riêng.',
  },
  build(after, box, log) {
    const steps = [
      { id: 'phase', fn: 'CampusSceneBuilder.apply()', t: 'Hình khối tạm' }, { id: 'ground', fn: '_paint_ground()', t: 'Nền đường, cỏ' }, { id: 'fence', fn: '_fences()', t: 'Hàng rào', need: 1 },
      { id: 'props', fn: '_data_props()', t: 'Đèn đường', need: 1 }, { id: 'gate', fn: 'ART_SET_SCENE.instantiate()', t: 'Cổng A' },
      { id: 'build', fn: '_buildings()', t: 'Nhà nháp', own: 1 }, { id: 'tree', fn: '_trees()', t: 'Cây', need: 1, own: 1 }, { id: 'vis', fn: '_placeholder_visibility()', t: 'Ẩn hình tạm', need: 1, own: 1 }];
    let kind = 'campus', done = new Set(), moved = false; const go = runner(box);
    const R = (x, y, w, hh, f) => s('rect', { x, y, width: w, height: hh, fill: f });
    const art = {
      phase: () => [R(30, 26, 60, 40, '#b9b7cc'), R(210, 20, 70, 46, '#b9b7cc'), R(110, 84, 14, 14, '#b9b7cc'), R(196, 90, 14, 14, '#b9b7cc'), R(24, 100, 14, 14, '#b9b7cc')],
      ground: () => [R(0, 0, 320, 180, '#8fbf6a'), ...[[14, 8], [96, 30], [180, 12], [290, 70], [60, 80], [230, 130], [20, 140], [270, 160]].map(([x, y]) => R(x, y, 4, 2, '#79a957')), R(140, 0, 40, 180, '#a9a7b8'), R(0, 128, 320, 20, '#a9a7b8'), R(159, 4, 2, 120, '#d9d8e2')],
      fence: () => Array.from({ length: 16 }, (_, i) => i).filter(i => i < 6 || i > 9).flatMap(i => [R(i * 20 + 2, 156, 3, 14, '#5d5b74'), R(i * 20, 160, 20, 2, '#5d5b74'), R(i * 20, 166, 20, 2, '#5d5b74')]),
      props: () => [[132, 60], [184, 60], [132, 108], [184, 108]].flatMap(([x, y]) => [R(x, y, 2, 16, '#3b3950'), R(x - 2, y - 3, 6, 4, '#f3d77a')]),
      gate: () => { const g = s('g', { cls: 'gate', transform: `translate(${moved ? 12 : 0} 0)` }, R(124, 146, 8, 26, '#c8553d'), R(188, 146, 8, 26, '#c8553d'), R(122, 142, 76, 6, '#e7e4d8'), s('text', { x: 160, y: 140, 'text-anchor': 'middle', 'font-size': 9, 'font-weight': 700, fill: '#222034' }, 'CỔNG A')); return [g]; },
      build: () => [[30, 22, 60, 46], [210, 16, 70, 52]].flatMap(([x, y, w, hh]) => [R(x, y, w, hh, '#ece9dc'), R(x, y, w, 7, '#4a6fb5'), ...Array.from({ length: Math.floor(w / 12) }, (_, i) => [R(x + 5 + i * 12, y + 13, 6, 8, '#7fa7cf'), R(x + 5 + i * 12, y + 28, 6, 8, '#7fa7cf')]).flat()]),
      tree: () => [[110, 78], [196, 84], [24, 94]].flatMap(([x, y]) => [R(x + 5, y + 14, 4, 8, '#7a5236'), R(x, y, 14, 14, '#3f7d43'), R(x + 3, y - 4, 8, 6, '#4f9654')]),
      vis: () => [],
    };
    const order = ['ground', 'phase', 'fence', 'props', 'build', 'tree', 'gate'];
    const svg = s('svg', { viewBox: '0 0 320 180', cls: 'campus', role: 'img', 'aria-label': 'Khuôn viên đang dựng', 'shape-rendering': 'crispEdges' }), list = h('ol', { cls: 'steps' }), out = h('p', { cls: 'simout', role: 'status' }), row = h('div', { cls: 'row' }), segs = h('div', { cls: 'segs' });
    const visible = () => kind === 'gate' ? steps.filter(x => !x.own) : steps;
    function paint() {
      svg.replaceChildren(R(0, 0, 320, 180, '#dcdbe6'));
      for (const id of order) if (done.has(id) && !(id === 'phase' && done.has('vis'))) add(svg, art[id]());
      list.replaceChildren(...visible().map((x, i) => h('li', { cls: (done.has(x.id) ? 'done ' : '') + (x.own ? 'own' : '') }, after ? h('span', {}, x.t, ' ', h('code', {}, x.fn)) : h('button', { type: 'button', onclick: () => free(x) }, x.t, ' ', h('code', {}, x.fn)))));
    }
    function free(x) {
      if (x.need && !done.has('phase')) { log(`${x.t}: chưa dựng được`, 'bad'); out.textContent = 'Sai thứ tự: phải dựng “Hình khối tạm” trước bước này.'; return; }
      done.add(x.id); log(`Bạn: ${x.t}`); paint(); if (steps.every(k => done.has(k.id))) out.textContent = 'Dựng đủ, nhưng chính bạn phải nhớ thứ tự. Người gọi tiếp theo cũng vậy.';
    }
    const run = again => {
      done = new Set(again ? ['gate'] : []); paint(); log.clear(); out.textContent = '';
      log(`Bạn gọi ${kind === 'gate' ? 'GateDemoBuilder' : 'CampusPixelBuilder'}: dựng đi`, 'good'); if (kind === 'campus') log('CampusPixelBuilder gọi class cha GateDemoBuilder');
      go(visible().map(x => () => { if (x.id === 'gate' && again) log('Cổng A đã có: giữ nguyên', 'good'); else log(`${x.own ? 'CampusPixelBuilder' : 'GateDemoBuilder'}: ${x.t}`); done.add(x.id); paint(); }), 420).then(ok => { if (ok) { log('Xong hết các bước'); out.textContent = again ? 'Dựng lại xong. Riêng cổng A được giữ nguyên, kể cả khi bạn đã dời nó bằng tay.' : 'Dựng xong. Bạn chỉ ra lệnh một lần, builder tự làm đúng thứ tự.'; tools(); } });
    };
    function tools() {
      row.replaceChildren(after ? btn(done.has('gate') ? 'Dựng lại' : 'Dựng bản đồ', () => run(done.has('gate')), 'primary') : btn('Xóa, làm lại', () => { done.clear(); log.clear(); out.textContent = ''; paint(); }),
        after && done.has('gate') ? btn('Dời cổng A bằng tay', () => { moved = !moved; paint(); log('Bạn dời cổng A bằng tay'); }) : '');
      segs.replaceChildren(...(after ? [['gate', 'Bản đồ cổng A'], ['campus', 'Bản đồ cả trường']] : []).map(([k, t]) => h('button', { type: 'button', cls: 'seg', 'aria-pressed': String(k === kind), onclick: () => { kind = k; done.clear(); moved = false; out.textContent = ''; log.clear(); paint(); tools(); } }, t)));
    }
    box.append(segs, h('div', { cls: 'cols' }, h('div', {}, svg), h('div', {}, list)), row, out);
    paint(); tools();
  },
};
