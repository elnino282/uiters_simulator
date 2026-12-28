SIMS.command = {
  task: 'Bấm vài phím để điều khiển cầu thủ. Rồi bấm “Làm mất gói kế tiếp”, tức là cho một lần gửi qua mạng bị lạc, và bấm Nhảy. Xem cú nhảy có tới máy chủ không.',
  watch: {
    before: '“Gói” là một lần gửi dữ liệu qua mạng. Ở đây mỗi phím giống một lời nói miệng: nói xong là thôi. Mất gói là mất luôn cú nhảy, vì không có phiếu nào được giữ để gửi lại.',
    after: 'Mỗi lần bấm thành một phiếu `Intent` có số thứ tự. Mỗi gói chở phiếu mới và hai phiếu ngay trước, nên mất một gói thì gói sau vẫn mang đủ. Phiếu nào nhận rồi thì máy chủ bỏ qua. Phiếu chỉ ghi dữ liệu, `MatchSim` đọc rồi mới làm, nên đây chỉ là Command một phần. Hình này làm gọn cho dễ nhìn: trong game, nhịp nào cũng có một phiếu, và gói thường chỉ tới muộn chứ không mất.',
  },
  build(after, box, log) {
    const keys = [['Trái', -1, 0], ['Phải', 1, 0], ['Nhảy', 0, 4], ['Ném', 0, 1]];
    let seq = 0, sent = [], queued = 0, drop = false, busy = false, x = 50;
    const man = h('i', { cls: 'man cli' }), court = h('div', { cls: 'track court1' }, h('span', { cls: 'tname' }, 'Trận đấu ở máy chủ (MatchSim)'), man); man.style.left = '50%';
    const pend = h('ul', { cls: 'intents' }), wire = h('div', { cls: 'wire' }), q = h('ul', { cls: 'intents' }), out = h('p', { cls: 'simout', role: 'status' });
    const name = it => keys.find(k => k[1] === it.dx && k[2] === it.b)[0];
    const chip = (it, cls = '') => h('li', { cls }, h('b', {}, '#' + it.seq), ' ', name(it));
    const act = it => { if (it.dx) { x = clamp(x + it.dx * 9, 8, 92); man.style.left = x + '%'; man.style.setProperty('--f', it.dx); } else flash(man, it.b === 4 ? 'jump' : 'throw', 500); };
    const dropBtn = btn('Làm mất gói kế tiếp', () => { drop = !drop; dropBtn.classList.toggle('on', drop); }, 'small');
    function press(dx, b) {
      if (busy) return; busy = true;
      const it = { seq: ++seq, dx, b }, lost = drop; drop = false; dropBtn.classList.remove('on');
      if (after) {
        sent.push(it); if (sent.length > 6) sent.shift();
        pend.replaceChildren(...sent.map((k, i) => chip(k, i >= sent.length - 3 ? 'inpack' : '')));
        log(`Máy bạn viết phiếu #${it.seq}: ${name(it)}, giữ lại rồi gửi`);
      }
      const pack = after ? sent.slice(-3) : [it];
      const pk = h('span', { cls: 'packet' + (lost ? ' lost' : '') }, after ? pack.map(k => '#' + k.seq).join(' ') : `“${name(it).toLowerCase()}”`);
      wire.replaceChildren(pk);
      setTimeout(() => {
        busy = false; if (!box.isConnected) return;
        if (lost) { log(after ? `Mất gói chở ${pack.map(k => '#' + k.seq).join(', ')}. Phiếu #${it.seq} máy bạn vẫn giữ, sẽ đi cùng gói sau.` : `Mất gói. “${name(it)}” biến mất, không còn gì để gửi lại.`, 'bad'); out.textContent = after ? 'Gói đã mất. Bấm thêm một phím bất kỳ để xem phiếu bị mất tới nơi.' : 'Máy chủ không bao giờ nhận được thao tác này.'; return; }
        out.textContent = '';
        for (const k of pack) {
          if (after && k.seq <= queued) { log(`Phiếu #${k.seq} đã nhận rồi, máy chủ bỏ qua`); continue; }
          const late = after && k.seq !== it.seq; queued = k.seq; act(k); q.append(chip(k, late ? 'late' : '')); while (q.children.length > 6) q.firstChild.remove();
          log(after ? `Máy chủ xếp hàng phiếu #${k.seq}, rồi \`MatchSim\` đọc và làm: ${name(k)}${late ? ' (cứu từ gói bị mất)' : ''}` : `Máy chủ nghe “${name(k).toLowerCase()}” và làm luôn`, late ? 'good' : '');
        }
      }, reduced() ? 250 : 650);
    }
    add(box, [h('div', { cls: 'row wrap' }, keys.map(([t, dx, b]) => btn(t, () => press(dx, b), 'keycap')), dropBtn),
      after && h('div', { cls: 'cols thirds' }, h('div', {}, h('h5', {}, 'Máy bạn giữ (MatchClient)'), pend), h('div', {}, h('h5', {}, 'Máy chủ xếp hàng (ServerMatch)'), q)), h('h5', {}, 'Trên đường truyền'), wire, court, out]);
  },
};
