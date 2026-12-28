SIMS.observer = {
  task: 'Bấm “Hoàn thành bước” để làm nhiệm vụ đầu game. Thử tắt bớt người nghe rồi bấm tiếp.',
  watch: {
    before: '`QuestTracker` phải biết và gọi thẳng từng nơi. Bỏ bớt một nơi thì lời gọi tới nơi đó hỏng, các dòng phía sau không chạy nữa.',
    after: '`QuestTracker` chỉ báo tin. Signal giữ danh sách giúp nó: ai đã `connect` thì nhận được. Ở đây có hai tin: `quest_updated` là xong một bước, `quest_completed` là xong cả nhiệm vụ. `UiAudio` chỉ nghe tin sau.',
  },
  build(after, box, log) {
    const steps = ['Trình giấy báo ở cổng A', 'Vào tòa A nhận thẻ sinh viên', 'Nhận áo polo UIT ở quầy', 'Chơi một ván hoặc ghé cây đàn'];
    const obs = [
      { id: 'QuestHud', does: 'Đổi chữ trên thẻ nhiệm vụ', on: true, sig: ['updated', 'completed'], direct: 'hud.show_step(step)', look: st => st < 4 ? steps[st] : 'Hoàn thành' },
      { id: 'GameplayRoot', does: 'Cho nhân vật nói câu nối tiếp', on: true, sig: ['updated'], direct: 'root.say_follow_up(step)', look: st => st === 0 ? 'Đang chờ' : st < 4 ? 'Xét câu nối tiếp của bước ' + st : 'Không nghe tin này' },
      { id: 'GuidanceWiring', does: 'Chỉ mũi tên tới đích mới', on: true, sig: ['updated', 'completed'], direct: 'guidance.point_to(target)', look: st => st < 4 ? '➝ ' + ['cổng A', 'tòa A', 'quầy đồng phục', 'sân và đàn'][st] : 'Đi dạo các điểm chơi' },
      { id: 'UiAudio', does: 'Phát tiếng báo xong nhiệm vụ', on: true, sig: ['completed'], direct: 'audio.play("quest_done")', look: st => st < 4 ? 'Im lặng' : '♪ Xong nhiệm vụ' },
    ];
    let st = 0; const go = runner(box);
    const subject = h('div', { cls: 'node subject' }, h('b', {}, 'QuestTracker'), h('span', {}, ''));
    const list = h('div', { cls: 'obslist' });
    for (const o of obs) {
      const sw = h('input', { type: 'checkbox', checked: true, onchange: e => { o.on = e.target.checked; o.el.classList.toggle('off', !o.on); log(after ? `${o.id} ${o.on ? 'đăng ký: connect' : 'hủy đăng ký: disconnect'}(quest_${o.sig.join(', quest_')})` : `${o.id} ${o.on ? 'có lại' : 'bị bỏ ra'}`); } });
      o.val = h('span', { cls: 'val' }, o.look(0));
      o.el = h('div', { cls: 'node obs' }, h('label', { cls: 'check' }, sw, h('b', {}, o.id)), h('span', { cls: 'soft' }, o.does), o.val);
      list.append(o.el);
    }
    const paint = () => { subject.lastChild.textContent = st < 4 ? `Bước ${st + 1}/4: ${steps[st]}` : 'Đã xong nhiệm vụ'; act.textContent = st < 4 ? 'Hoàn thành bước' : 'Làm lại từ đầu'; };
    const act = btn('', () => {
      if (st >= 4) { st = 0; obs.forEach(o => o.val.textContent = o.look(0)); log.clear(); paint(); return; }
      st++; paint(); flash(subject);
      const kind = st < 4 ? 'updated' : 'completed', now = st;
      if (after) {
        const seq = [() => log(`QuestTracker báo “${st < 4 ? 'xong một bước' : 'xong cả nhiệm vụ'}”: quest_${kind}.emit(quest${st < 4 ? ', ' + st : ''})`, 'good')];
        for (const o of obs) if (o.on && o.sig.includes(kind)) seq.push(() => { o.val.textContent = o.look(now); flash(o.el); log(`${o.id} nhận quest_${kind}`); });
        go(seq, 420);
      } else {
        const seq = [];
        for (const o of obs) if (o.sig.includes(kind)) {
          seq.push(() => { log(`QuestTracker gọi thẳng ${o.id}: ${o.direct}`, o.on ? '' : 'bad'); if (o.on) { o.val.textContent = o.look(now); flash(o.el); } else { flash(o.el, 'fail'); log(`Lỗi: không còn ${o.id} để gọi. Các lời gọi sau không chạy.`, 'bad'); } });
          if (!o.on) break;
        }
        go(seq, 420);
      }
    }, 'primary');
    box.append(h('div', { cls: 'cols obs' }, h('div', { cls: 'pane' }, h('h5', {}, 'Subject'), subject, act), h('div', { cls: 'pane' }, h('h5', {}, after ? 'Observer: bỏ chọn để ngừng nghe' : 'Bị gọi thẳng: bỏ chọn để bỏ bớt một nơi'), list)));
    paint();
  },
};
