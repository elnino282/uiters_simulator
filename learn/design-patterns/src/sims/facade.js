SIMS.facade = {
  task: 'Lan đang ngồi ở bàn bida rồi rời phòng. Cho Lan mất mạng hoặc tự rời, rồi xem bốn bộ phận có được báo đủ không.',
  watch: {
    before: '`NetServer` phải tự nhớ gọi đủ bốn bộ phận. Bật “quên một lời gọi” rồi cho Lan rời phòng: Lan đã đi mà ghế ở bàn bida vẫn bị giữ.',
    after: '`NetServer` chỉ gọi hub một dòng. Hub báo đủ cả bốn bộ phận. Riêng bida có hai cách gọi, một cho mất mạng và một cho tự rời. Hub nhớ giúp chuyện đó, `NetServer` không phải biết.',
  },
  build(after, box, log) {
    let forget = false; const go = runner(box);
    const subs = [['lobbies', 'Phòng chờ chung'], ['basketball', 'Bóng rổ'], ['badminton', 'Cầu lông'], ['pool', 'Bida']];
    const el = {}, name = Object.fromEntries(subs);
    const node = (id, t, d, cls = '') => el[id] = h('div', { cls: 'node ' + cls }, h('b', {}, t), h('span', {}, d));
    const seat = h('p', { cls: 'seat' });
    const reset = () => { seat.className = 'seat'; seat.textContent = 'Bàn bida: Lan đang ngồi'; Object.values(el).forEach(x => x.classList.remove('lit', 'fail')); };
    const calls = d => [['lobbies', `lobbies.peer_left(peer, ${d})`], ['basketball', 'basketball.peer_left(peer)'], ['badminton', `badminton.peer_left(peer, ${d})`], ['pool', d ? 'pool.peer_left(peer)' : 'pool.leave(peer)']];
    const leave = d => () => {
      log.clear(); reset(); const who = after ? 'Hub' : 'NetServer';
      const seq = after ? [() => { flash(el.server); log(`NetServer báo hub: “Lan vừa rời phòng” \`match_hub.peer_left(peer, ${d})\``, 'good'); }, () => flash(el.hub)] : [() => flash(el.server)];
      for (const [id, t] of calls(d)) {
        if (!after && forget && id === 'pool') { seq.push(() => { flash(el.pool, 'fail', 4000); log('Quên báo Bida. Máy không báo lỗi.', 'bad'); seat.className = 'seat bad'; seat.textContent = 'Bàn bida: Lan đã đi nhưng ghế vẫn bị giữ'; }); continue; }
        seq.push(() => { flash(el[id]); log(`${who} báo ${name[id]} \`${t}\``); if (id === 'pool') { seat.className = 'seat good'; seat.textContent = d ? 'Bàn bida: Lan mất mạng, xử lý theo luật chờ quay lại' : 'Bàn bida: Lan tự rời, ghế được giải quyết ngay'; } });
      }
      go(seq, 560);
    };
    const uses = ['mỗi nhịp game', 'có người rời', 'mở phòng mới', 'có người vào phòng', 'đếm số trận'];
    const count = h('p', { cls: 'soft' }, `Máy chủ có năm lúc cần cả bốn bộ phận: ${uses.join(', ')}. ` + (after ? 'Mỗi lúc chỉ gọi hub một lần.' : 'Lúc nào cũng phải tự gọi đủ bốn.'));
    const cb = h('label', { cls: 'check' }, h('input', { type: 'checkbox', onchange: e => { forget = e.target.checked; } }), ' Lập trình viên quên một lời gọi');
    add(box, [h('div', { cls: 'row' }, btn('Lan mất mạng', leave(true), 'primary'), btn('Lan bấm rời phòng', leave(false))), !after && cb,
      h('div', { cls: 'flow' + (after ? ' three' : '') }, node('server', 'NetServer', 'Client, bên gọi'), after && node('hub', 'ServerMatchHub', 'Facade, gọi tắt là hub', 'hub'), h('div', { cls: 'subs' }, subs.map(([id, t]) => node(id, t, 'Hệ con')))), seat, count]);
    reset();
  },
};
