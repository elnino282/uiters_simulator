SIMS['template-method'] = {
  task: 'Kéo thanh lực xuống rồi thả để đánh bida. Sau đó bật “cuộc gọi đến” và kéo lại lần nữa.',
  watch: {
    before: 'Hai vùng chép cùng một đoạn xử lý ngón tay. Phần “có cuộc gọi đến thì hủy” chỉ được thêm vào ô điểm xoáy, còn thanh lực bị quên. Vì vậy thanh lực vẫn đánh khi có cuộc gọi đến.',
    after: 'Class cha `PoolPointer` giữ thứ tự nhấn, kéo, thả. Class con chỉ viết phần riêng trong các hook, ví dụ `_dragged()` khi kéo. Phần “có cuộc gọi đến thì hủy” viết một lần ở class cha, nên vùng nào cũng đúng.',
  },
  build(after, box, log) {
    const DEAD = 0.04;
    let kind = 'bar', call = false;
    const segs = h('div', { cls: 'segs' }), pad = h('div', { cls: 'pads' }), out = h('p', { cls: 'simout', role: 'status' });
    const cb = h('input', { type: 'checkbox', onchange: e => { call = e.target.checked; } });
    const names = { bar: 'PoolPowerBar', spin: 'PoolSpinPicker' };
    function draw() {
      segs.replaceChildren(...[['bar', 'Thanh lực'], ['spin', 'Ô điểm xoáy']].map(([k, t]) => h('button', { type: 'button', cls: 'seg', 'aria-pressed': String(k === kind), onclick: () => { kind = k; log.clear(); out.textContent = ''; draw(); } }, t)));
      pad.replaceChildren(kind === 'bar' ? bar() : spin());
    }
    // Bản “trước” không có class cha: cả hai phần đều nằm trong class của vùng đó.
    const cha = t => log(after ? `class cha: ${t}` : `${names[kind]}: ${t} (đoạn chép tay)`), con = t => log(after ? `  class con ${names[kind]}: ${t}` : `  phần riêng: ${t}`, 'hook');
    // Ô điểm xoáy không cần làm gì khi thả hay khi bị hủy, nên không viết hai hook này.
    const skip = (when, hook) => log(after ? `  class con không viết ${hook}, bản rỗng ở class cha chạy` : `  không có việc riêng khi ${when}`, 'hook');
    function hold(el, on) {
      let holder = null, moved = 0;
      const at = e => { const r = el.getBoundingClientRect(); return [clamp((e.clientX - r.left) / r.width, 0, 1), clamp((e.clientY - r.top) / r.height, 0, 1)]; };
      const cancel = () => { if (holder == null) return; holder = null; if (after || kind === 'spin') { cha('bị cắt ngang thì hủy, cancel()'); on.cancelled(); } else { cha('mất ngón tay, tưởng là đã thả, _let_go()'); on.released(); out.textContent += ' Bạn không hề thả tay: cuộc gọi đến làm điện thoại hủy chạm.'; } };
      el.addEventListener('pointerdown', e => { if (holder != null) return; e.preventDefault(); log.clear(); out.textContent = ''; holder = e.pointerId; moved = 0; try { el.setPointerCapture(e.pointerId); } catch {} cha('có người nhấn, _take()'); con('đồng ý nhận, _accepts()'); con('làm việc khi nhấn, _pressed()'); on.pressed(...at(e)); });
      el.addEventListener('pointermove', e => { if (holder !== e.pointerId) return; if (moved++ === 0) { cha('tay đang kéo, _move()'); con('làm việc khi kéo, _dragged()'); } on.dragged(...at(e)); if (call && moved > 8) { out.textContent = 'Có cuộc gọi đến.'; cancel(); } });
      el.addEventListener('pointerup', e => { if (holder !== e.pointerId) return; holder = null; cha('tay đã thả, _let_go()'); on.released(); });
      el.addEventListener('pointercancel', cancel);
      el.addEventListener('keydown', e => { if (!on.key) return; const r = on.key(e.key); if (r) { e.preventDefault(); if (r !== true) { cha('đã thả, _let_go()'); on.released(); } } });
    }
    function bar() {
      const fill = h('i'), cue = h('b'), num = h('span', { cls: 'pct' }, '0%');
      const el = h('div', { cls: 'powerbar', tabindex: 0, role: 'slider', 'aria-label': 'Thanh lực: mũi tên xuống để kéo, Enter để thả', 'aria-valuemin': 0, 'aria-valuemax': 100, 'aria-valuenow': 0 }, fill, cue, num);
      let shown = 0, start = 0;
      const show = v => { shown = clamp(v, 0, 1); fill.style.height = shown * 100 + '%'; cue.style.top = shown * 100 + '%'; num.textContent = Math.round(shown * 100) + '%'; el.setAttribute('aria-valuenow', Math.round(shown * 100)); };
      hold(el, {
        pressed: (x, y) => { start = y; show(0); }, dragged: (x, y) => show(y - start),
        released: () => { con('làm việc khi thả, _released()'); const pw = shown; show(0); if (pw >= DEAD) { log(`xin đánh với lực ${Math.round(pw * 100)}%, shot_asked`, 'good'); out.textContent = `Đánh với lực ${Math.round(pw * 100)}%.`; } else out.textContent = 'Kéo dưới 4%: coi như đổi ý, không đánh.'; },
        cancelled: () => { con('đưa lực về 0, _cancelled()'); show(0); out.textContent = 'Có cuộc gọi đến: hủy lượt kéo, không đánh.'; },
        key: k => k === 'ArrowDown' ? (show(shown + 0.1), true) : k === 'ArrowUp' ? (show(shown - 0.1), true) : k === 'Enter' ? 'go' : false,
      });
      return h('div', { cls: 'padwrap' }, el, h('p', { cls: 'soft' }, 'Giữ và kéo xuống. Thả tay là đánh.'));
    }
    function spin() {
      const dot = h('i'), el = h('div', { cls: 'spinball', role: 'img', 'aria-label': 'Bi cái: kéo chấm đỏ để chọn điểm chạm' }, dot);
      const put = (x, y) => { let dx = (x - 0.5) * 2 / 0.78, dy = (y - 0.5) * 2 / 0.78; const l = Math.hypot(dx, dy); if (l > 1) { dx /= l; dy /= l; } dot.style.left = 50 + dx * 39 + '%'; dot.style.top = 50 + dy * 39 + '%'; out.textContent = Math.abs(dy) < 0.2 && Math.abs(dx) < 0.2 ? 'Chạm giữa bi.' : dy < -0.2 ? 'Bi cái sẽ lăn theo.' : dy > 0.2 ? 'Bi cái sẽ giật lùi.' : 'Bi cái sẽ xoáy ngang.'; };
      hold(el, { pressed: put, dragged: put, released: () => skip('thả', '_released()'), cancelled: () => skip('bị hủy', '_cancelled()') });
      return h('div', { cls: 'padwrap' }, el, h('p', { cls: 'soft' }, 'Cũng nhấn, kéo, thả. Ở đây kéo là để đặt chấm đỏ.'));
    }
    box.append(segs, pad, h('label', { cls: 'check' }, cb, ' Có cuộc gọi đến khi đang kéo'), out);
    draw();
  },
};
