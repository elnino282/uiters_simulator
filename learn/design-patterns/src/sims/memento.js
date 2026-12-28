SIMS.memento = {
  task: 'Giữ nút sang trái, sang phải để chạy. Bấm “Rớt mạng nửa giây” giữa lúc đang chạy rồi nhìn khoảng cách giữa hai nhân vật.',
  watch: {
    before: 'Ở đây server không gửi bản chụp nào về, máy bạn tự tính chỗ đứng của nhân vật. Rớt mạng một lần là hai bên lệch nhau mãi. Không dùng Memento thì vẫn sửa được, nhưng phải tự kể ra từng giá trị của trận để gửi.',
    after: 'Mỗi giây 20 lần, trận đấu ở server tự chụp mình thành dãy byte rồi được gửi đi. Máy bạn giữ tối đa 12 bản, không mở ra xem. Trận trên máy bạn tự đọc bản mới nhất, rồi tính tiếp các phím bạn vừa bấm mà server chưa trả lời. Nhờ vậy lệch rồi vẫn tự khớp lại. Nút “Rớt mạng” là giả định để dễ thấy: trong game thật, dữ liệu tới trễ chứ không mất.',
  },
  build(after, box, log) {
    const TICK = 1000 / 60, SPEED = 2.1, EVERY = 3, KEPT = 12;
    let dir = 0, tick = 0, seq = 0, server = 160, client = 160, lost = 0, lag = 9, lastDir = 0, acked = 0;
    let up = [], down = [], pending = [], snaps = [], lastLog = 0;
    const W = 600;
    const track = (name, cls) => { const m = h('i', { cls: 'man ' + cls }); return [h('div', { cls: 'track' }, h('span', { cls: 'tname' }, name), m), m]; };
    const [t1, m1] = track('Server (sự thật)', 'srv'), [t2, m2] = track('Màn hình của bạn', 'cli');
    const ring = h('div', { cls: 'ring' }, Array.from({ length: KEPT }, () => h('i'))), off = h('strong', { cls: 'num' }, '0'), pend = h('span', { cls: 'num' }, '0');
    const bytes = h('code', { cls: 'bytes' }, '');
    const hold = (label, d, name) => { const b = h('button', { type: 'button', cls: 'btn big', 'aria-label': name }, icon(label, 26)); const on = e => { e.preventDefault(); dir = d; b.classList.add('down'); }, offf = () => { if (dir === d) dir = 0; b.classList.remove('down'); };
      b.addEventListener('pointerdown', e => { try { b.setPointerCapture(e.pointerId); } catch {} on(e); }); b.addEventListener('pointerup', offf); b.addEventListener('pointercancel', offf);
      b.addEventListener('keydown', e => { if (e.key === ' ' || e.key === 'Enter') on(e); }); b.addEventListener('keyup', offf); b.addEventListener('blur', offf); return b; };
    const range = h('input', { type: 'range', min: 0, max: 18, value: lag, 'aria-label': 'Độ trễ một chiều', oninput: e => { lag = +e.target.value; lagT.textContent = Math.round(lag * TICK) + ' ms'; } }), lagT = h('span', { cls: 'num' }, Math.round(lag * TICK) + ' ms');
    add(box, [h('div', { cls: 'court' }, t1, t2), h('div', { cls: 'row' }, hold('left', -1, 'Giữ để chạy sang trái'), hold('right', 1, 'Giữ để chạy sang phải'), btn('Rớt mạng nửa giây', () => { lost = 30; log('Mọi phím bạn bấm trong nửa giây này không tới được server', 'bad'); })),
      h('label', { cls: 'rangeline' }, 'Trễ mỗi chiều ', range, lagT), h('p', { cls: 'simout' }, 'Lệch nhau: ', off, ' px', after && [' · Thao tác server chưa trả lời: ', pend]),
      after && h('div', { cls: 'caretaker' }, h('span', { cls: 'soft' }, 'Các bản chụp máy bạn đang giữ (tối đa 12)'), ring, bytes)]);
    const step = (x, d) => clamp(x + d * SPEED, 24, W - 24);
    function sim() {
      tick++;
      // client
      seq++; const it = { seq, d: dir }; pending.push(it); if (pending.length > 64) pending.shift();
      if (lost > 0) lost--; else up.push({ at: tick + lag, it });
      if (!after) client = step(client, dir);
      // server: mỗi tick dùng Intent mới nhất đã tới; gói mất thì đứng yên
      let got = false;
      while (up.length && up[0].at <= tick) { const x = up.shift().it; server = step(server, x.d); acked = x.seq; got = true; }
      if (after && tick % EVERY === 0) down.push({ at: tick + lag, x: server, ack: acked, tick });
      while (down.length && down[0].at <= tick) {
        const sn = down.shift(); snaps.push(sn); if (snaps.length > KEPT) snaps.shift();
        if (performance.now() - lastLog > 1400) { lastLog = performance.now(); log(`Server: trận đấu tự chụp mình ở nhịp ${sn.tick}`); log(`Máy bạn: trận tự đọc bản chụp đó, tính tiếp ${pending.filter(q => q.seq > sn.ack).length} thao tác`, 'good'); }
      }
      if (after && snaps.length) {
        const sn = snaps[snaps.length - 1];
        while (pending.length && pending[0].seq <= sn.ack) pending.shift();
        client = sn.x; for (const q of pending.slice(0, 30)) client = step(client, q.d);
      }
    }
    let prev = performance.now(), acc = 0;
    (function frame(now) {
      if (!box.isConnected && now > prev + 50) return;
      acc = Math.min(acc + Math.max(0, now - prev), 120); prev = now;
      while (acc >= TICK) { acc -= TICK; sim(); }
      m1.style.left = server / W * 100 + '%'; m2.style.left = client / W * 100 + '%';
      for (const [m, d] of [[m1, dir], [m2, dir]]) m.classList.toggle('run', d !== 0);
      if (dir && dir !== lastDir) { lastDir = dir; m1.style.setProperty('--f', dir); m2.style.setProperty('--f', dir); }
      off.textContent = Math.abs(Math.round(server - client)); pend.textContent = pending.length;
      if (after) { [...ring.children].forEach((c, i) => c.classList.toggle('on', i < snaps.length)); const sn = snaps[snaps.length - 1]; if (sn && tick % 6 === 0) bytes.textContent = hex(sn); }
      requestAnimationFrame(frame);
    })(prev);
    // Vài byte đầu của bản chụp: tick (u32) rồi hạt giống ngẫu nhiên. Client không đọc hiểu, chỉ giữ.
    const hex = sn => [sn.tick & 255, sn.tick >> 8 & 255, 0, 0, 0x2a, 0, 0, 0, Math.round(sn.x) & 255, Math.round(sn.x) >> 8].map(b => b.toString(16).padStart(2, '0')).join(' ') + ' …';
  },
};
