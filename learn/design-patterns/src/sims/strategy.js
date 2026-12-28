SIMS.strategy = {
  task: 'Bạn là người chơi. Chọn một trò, thử gian lận, rồi gửi kết quả lên server xem điểm nào được lưu. Ở đây “client” là máy người chơi, không phải vai Client của pattern.',
  watch: {
    before: 'Bước nào của phần luật cũng có một chuỗi rẽ nhánh theo tên trò, giống nhiều câu `if` nối nhau. Bấm “Thêm trò Đá cầu” rồi đếm số chỗ phải sửa trong một file đang chạy tốt.',
    after: 'Đổi trò thì các bước chấm đứng yên, đó là Context. Chỉ khối luật cắm vào giữa thay đổi, đó là ConcreteStrategy. Bấm “Thêm trò Đá cầu” để so số chỗ phải sửa.',
  },
  build(after, box, log) {
    const games = [
      { id: 'basketball_shootout', name: 'Ném bóng', cls: 'ShootoutScoreGame', say: c => [['Các cú ném gửi kèm', 'vào, vào, trượt, vào (3đ), vào (3đ)'], ['Điểm tự khai', c ? '9999' : '12']],
        run: c => ({ check: 'các cú ném là số, không quá 60 cú: hợp lệ', count: `recount() đếm lại từng cú ném: ${c ? 'đếm được 12, client khai 9999' : 'đếm được 12, khớp'}`, score: 12, warn: c && 'Ghi log chênh lệch, lưu 12.' }) },
      { id: 'piano', name: 'Đàn piano', cls: 'PianoScoreGame', say: c => [['Nốt server đã nghe', '46'], ['Nốt đánh trúng tự khai', c ? '90' : '46']],
        run: c => c ? { refuse: 'khai 90 nốt trúng nhưng server chỉ nghe 46' } : { check: 'khai 46 nốt, server cũng nghe 46 nốt: hợp lệ', count: 'trò này không đếm lại, giữ nguyên số đã gửi', score: 'điểm bài đàn' } },
      { id: 'pool_npc', name: 'Bida đấu máy', cls: 'PoolScoreGame', say: c => [['Tỉ số bi', c ? '12 : 3' : '5 : 7'], ['Người thắng', 'bạn (máy phạm lỗi ở bi số 8)']],
        run: c => c ? { refuse: 'không bên nào có quá 8 bi' } : { check: 'trong bida, bên ít bi hơn vẫn có thể thắng: hợp lệ', count: 'trò này không đếm lại, giữ nguyên số đã gửi', score: 5 } },
    ];
    let game = games[0], cheat = false, added = false;
    const go = runner(box), client = h('dl', { cls: 'kv' }), pick = h('div', { cls: 'segs' }), pipe = h('ol', { cls: 'pipe' }), out = h('p', { cls: 'simout', role: 'status' });
    const STEPS = [['_check()', 'Kiểm tra chung: đăng nhập, lượt, thời gian'], ['is_possible() / fits_play()', 'Kết quả có thể xảy ra không?'], ['recount()', 'Server tự đếm lại'], ['score()', 'Lượt này đáng bao nhiêu điểm?'], ['add_score()', 'Lưu và xếp hạng']];
    let rows = [];
    const cheatBox = h('input', { type: 'checkbox', onchange: e => { cheat = e.target.checked; draw(); } });
    const addBtn = btn('Thêm trò Đá cầu', () => { added = !added; addBtn.textContent = added ? 'Bỏ trò Đá cầu' : 'Thêm trò Đá cầu'; draw(); log.clear();
      if (added) after ? (log('Viết class luật mới `ShuttlecockScoreGame`, class con của `ScoreGame` (tên giả định)', 'good'), log('Đăng ký nó trong `ServerScores`', 'good'), log('2 chỗ. Quy trình chấm không bị mở ra.', 'good')) : (['is_at()', 'min_seconds()', 'is_possible()', 'recount()', 'score()', 'rewards()'].forEach(x => log(`Thêm một nhánh Đá cầu vào bước ${x}`, 'bad')), log('6 chỗ, xen giữa luật của các trò khác.', 'bad')); }, 'small');
    function draw() {
      out.textContent = '';
      pick.replaceChildren(...games.map(g => h('button', { type: 'button', cls: 'seg', 'aria-pressed': String(g === game), onclick: () => { game = g; draw(); log.clear(); } }, g.name)));
      client.replaceChildren(...game.say(cheat).flatMap(([k, v]) => [h('dt', {}, k), h('dd', { cls: cheat ? 'cheat' : '' }, v)]));
      rows = STEPS.map(([m, t], i) => {
        const rule = i > 0 && i < 4;
        return h('li', { cls: rule ? 'rule' : '' }, h('code', {}, m), h('span', {}, t),
          rule && (after ? h('b', { cls: 'plug' }, game.cls) : h('span', { cls: 'branches' }, [...games.map(g => h('i', { cls: g === game ? 'on' : '' }, g.name)), added && h('i', { cls: 'add' }, 'Đá cầu')])));
      });
      pipe.replaceChildren(...rows);
    }
    const send = btn('Gửi kết quả lên server', () => {
      log.clear(); out.textContent = ''; rows.forEach(r => r.classList.remove('lit', 'fail'));
      const r = game.run(cheat), who = after ? game.cls : 'nhánh ' + game.name;
      const step = (i, f) => () => { rows.forEach(x => x.classList.remove('lit')); rows[i].classList.add('lit'); f(); };
      const steps = [step(0, () => log('ServerScores → kiểm tra chung: hợp lệ'))];
      if (r.refuse) steps.push(step(1, () => { rows[1].classList.add('fail'); log(`${who} → ${r.refuse}`, 'bad'); out.textContent = 'Bị từ chối: kết quả này không thể xảy ra. Không lưu điểm nào.'; }));
      else steps.push(step(1, () => log(`${who} → ${r.check}`)), step(2, () => log(`${who} → ${r.count}`, r.warn ? 'bad' : '')), step(3, () => log(`${who} → lượt này được: ${r.score}`)), step(4, () => { log('ServerScores → lưu điểm và xếp hạng', 'good'); out.textContent = `Server lưu: ${r.score}${typeof r.score === 'number' ? ' điểm' : ''}. ${r.warn || ''}`; }));
      go(steps);
    }, 'primary');
    box.append(pick, h('div', { cls: 'cols' }, h('div', { cls: 'pane' }, h('h5', {}, 'Client gửi lên'), client, h('label', { cls: 'check' }, cheatBox, ' Sửa số để gian lận'), send), h('div', { cls: 'pane' }, h('h5', {}, 'ServerScores.finish_round()'), pipe, addBtn)), out);
    draw();
  },
};
