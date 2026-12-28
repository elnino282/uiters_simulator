SIMS.mediator = {
  task: 'Đứng cạnh bác bảo vệ và bấm E, rồi xem ai gọi ai. `detector` dò phím E, `quest_tracker` giữ nhiệm vụ, `dialogue` chạy lời thoại, `modes` nhớ bạn đang đi hay đang nói, `player` là nhân vật của bạn, `quest_hud` là thẻ nhiệm vụ, `prompt` là nhãn hiện phím E.',
  watch: {
    before: 'Mỗi thành phần phải tự giữ và tự gọi những thành phần khác. Thêm một thành phần là phải nối nó với nhiều thành phần cũ.',
    after: 'Các thành phần chỉ báo tin bằng signal. `GameplayRoot` nghe rồi quyết định ai làm gì tiếp theo. Đổi quy tắc phối hợp thì sửa một chỗ. Chỗ đó cũng dễ phình to: `GameplayRoot` nay dài 348 dòng.',
  },
  build(after, box, log) {
    const base = [['detector', 'detector'], ['quest', 'quest_tracker'], ['dialogue', 'dialogue'], ['modes', 'modes'], ['player', 'player'], ['hud', 'quest_hud'], ['prompt', 'prompt']];
    const extra = [['map', 'overlay_map', 'bản đồ'], ['sign', 'sign_view', 'màn hình đọc biển báo'], ['toast', 'toast', 'thông báo ngắn']];
    const direct = { base: [['detector', 'quest'], ['detector', 'dialogue'], ['detector', 'prompt'], ['dialogue', 'modes'], ['dialogue', 'player'], ['dialogue', 'hud'], ['dialogue', 'quest'], ['quest', 'hud'], ['modes', 'detector'], ['modes', 'player']],
      map: [['map', 'modes'], ['map', 'player'], ['map', 'dialogue'], ['map', 'hud'], ['map', 'detector']], sign: [['sign', 'modes'], ['sign', 'player'], ['sign', 'dialogue'], ['sign', 'map'], ['sign', 'detector']], toast: [['toast', 'dialogue'], ['toast', 'quest'], ['toast', 'map'], ['toast', 'modes']] };
    let n = 0, talking = false; const go = runner(box);
    const W = 520, H = 380, svg = s('svg', { viewBox: `0 0 ${W} ${H}`, cls: 'net', role: 'img', 'aria-label': 'Các thành phần và đường liên lạc' });
    const info = h('p', { cls: 'simout' });
    let nodes, pos, lines;
    function draw() {
      nodes = [...base, ...extra.slice(0, n)]; pos = {}; lines = {}; svg.replaceChildren();
      nodes.forEach(([id], i) => { const a = -Math.PI / 2 + i / nodes.length * Math.PI * 2; pos[id] = [W / 2 + Math.cos(a) * 190, H / 2 + Math.sin(a) * 150]; });
      pos.hub = [W / 2, H / 2];
      const ed = after ? nodes.map(([id]) => ['hub', id]) : [...direct.base, ...extra.slice(0, n).flatMap(([id]) => direct[id].filter(([a, b]) => pos[a] && pos[b]))];
      for (const [a, b] of ed) { const l = s('line', { x1: pos[a][0], y1: pos[a][1], x2: pos[b][0], y2: pos[b][1] }); lines[[a, b].sort()] = l; svg.append(l); }
      const put = (id, name, cls) => { const g = s('g', { cls: 'nd ' + cls, 'data-n': id, transform: `translate(${pos[id][0]} ${pos[id][1]})` }, s('rect', { x: -58, y: -17, width: 116, height: 34, rx: 3 }), s('text', { y: 5, 'text-anchor': 'middle' }, name)); svg.append(g); };
      nodes.forEach(([id, name]) => put(id, name, '')); if (after) put('hub', 'GameplayRoot', 'hub');
      info.textContent = `${nodes.length} thành phần, ${ed.length} đường liên lạc. ${after ? 'Thêm một thành phần: thêm một đường.' : 'Thêm một thành phần: thêm nhiều đường.'}`;
    }
    const send = (a, b, t) => () => { svg.querySelectorAll('.lit').forEach(x => x.classList.remove('lit')); lines[[a, b].sort()]?.classList.add('lit'); svg.querySelector(`[data-n="${b}"]`)?.classList.add('lit'); log(t); };
    const act = btn('Bấm E: nói chuyện', () => {
      log.clear(); talking = !talking; act.textContent = talking ? 'Kết thúc hội thoại' : 'Bấm E: nói chuyện';
      const A = after ? [
        send('detector', 'hub', '`detector` báo tin: người chơi vừa bấm E'), send('hub', 'quest', 'GameplayRoot hỏi `quest_tracker`: nhiệm vụ có lời thoại riêng không?'), send('hub', 'dialogue', 'GameplayRoot bảo `dialogue` mở lời thoại'),
        send('hub', 'modes', 'GameplayRoot bảo `modes` chuyển sang chế độ nói chuyện'), send('modes', 'hub', '`modes` báo tin: chế độ vừa đổi'), send('hub', 'hud', 'GameplayRoot bảo `quest_hud` ẩn thẻ nhiệm vụ'), send('hub', 'player', 'GameplayRoot bảo `player` đứng yên')]
        : [send('detector', 'quest', 'detector hỏi thẳng quest_tracker câu thoại'), send('detector', 'dialogue', 'detector tự mở dialogue'), send('dialogue', 'modes', 'dialogue tự đổi modes'), send('dialogue', 'player', 'dialogue tự khóa player'), send('dialogue', 'hud', 'dialogue tự ẩn quest_hud')];
      const B = after ? [
        send('dialogue', 'hub', '`dialogue` báo tin: đã nói xong'), send('hub', 'modes', 'GameplayRoot bảo `modes` quay về chế độ đi lại'), send('modes', 'hub', '`modes` báo tin: chế độ vừa đổi'), send('hub', 'hud', 'GameplayRoot bảo `quest_hud` hiện lại thẻ nhiệm vụ'),
        send('hub', 'player', 'GameplayRoot cho `player` đi lại'), send('hub', 'quest', 'GameplayRoot báo `quest_tracker`: đã nói chuyện với bác bảo vệ')]
        : [send('dialogue', 'modes', 'dialogue tự đổi modes về đi lại'), send('dialogue', 'player', 'dialogue mở khóa player'), send('dialogue', 'hud', 'dialogue hiện lại quest_hud'), send('dialogue', 'quest', 'dialogue báo quest_tracker đã nói chuyện')];
      go(talking ? A : B, 760);
    }, 'primary');
    const more = btn('Thêm thành phần', () => { n = (n + 1) % 4; draw(); more.textContent = n === 3 ? 'Bỏ các thành phần thêm' : 'Thêm thành phần'; if (n) log(after ? `Nối ${extra[n - 1][1]} (${extra[n - 1][2]}) với GameplayRoot` : `Nối ${extra[n - 1][1]} (${extra[n - 1][2]}) với ${direct[extra[n - 1][0]].filter(([a, b]) => pos[a] && pos[b]).length} thành phần cũ`, after ? 'good' : 'bad'); });
    box.append(h('div', { cls: 'row' }, act, more), svg, info);
    draw();
  },
};
