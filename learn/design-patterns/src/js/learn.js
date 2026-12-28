// Nội dung từng bước của ba chặng học một pattern. Mỗi bước là một mẩu nhỏ, đọc xong mới sang bước sau.
const DATA = JSON.parse(document.getElementById('data').textContent);
const G = DATA.general, ORDER = DATA.patterns.map(d => d.id), PATTERN = Object.fromEntries(DATA.patterns.map(d => [d.id, d]));
const ITEM = {}; // id → mục luyện tập
for (const d of DATA.patterns) for (const [type, list] of [['card', d.cards], ['quiz', d.quiz], ['viva', d.viva]]) for (const x of list) { x.type = type; x.pattern = d.id; ITEM[x.id] = x; }
for (const x of G.viva) { x.type = 'viva'; x.pattern = 'general'; ITEM[x.id] = x; }
for (const [k, b] of G.base.entries()) for (const x of b.asks) { x.type = 'quiz'; x.pattern = 'base'; x.lesson = k + 1; ITEM[x.id] = x; }
for (const x of G.drill) {
  // Biến bài nhận diện thành câu trắc nghiệm dùng chung giao diện.
  x.type = 'quiz'; x.pattern = 'general'; ITEM[x.id] = x;
  x.options = [x.a, ...x.vs].map(id => ({ t: PATTERN[id].name, ok: id === x.a, why: id === x.a ? x.why : `${PATTERN[id].name}: ${low(G.matrix.find(m => m.id === id).sign)}. Không khớp với tình huống này.`, id }));
}
function low(t) { return t[0].toLowerCase() + t.slice(1); }
const patternOf = id => ITEM[id]?.pattern;

// Ba chặng đầu là đường chính. Chặng 4 (Đào sâu) không bắt buộc: không tính vào tiến độ và lộ trình 6 giờ.
const STAGES = [
  { n: 1, t: 'Hiểu bản chất', min: 10, steps: ['Chuyện đời thường', 'Trước và sau', 'Ai làm gì', 'Khi nào dùng', 'Khác pattern nào', 'Tự nhớ lại'] },
  { n: 2, t: 'Trong game', min: 5, steps: ['Dùng ở đâu', 'Chơi thử', 'Vì sao dùng'] },
  { n: 3, t: 'Vấn đáp', min: 10, steps: ['Thẻ nhớ', 'Trắc nghiệm', 'Tập nói', 'Trả lời miệng', 'Cheat sheet'] },
  { n: 4, t: 'Đào sâu', optional: true, steps: ['Sơ đồ lớp', 'Sơ đồ tuần tự', 'Code từng dòng', 'Sơ đồ trong game', 'Luồng trong game', 'Code game', 'Lợi hại và nguồn'] },
];
const MAIN = STAGES.filter(st => !st.optional);
// Năm loại câu thầy cô hay hỏi. Câu viva cốt lõi nào cũng thuộc một loại; bốn loại đầu có thêm khung tập nói.
const KINDS = { 'la-gi': 'Là gì', 'vi-sao': 'Vì sao dùng', 'o-dau': 'Dùng ở đâu', khac: 'Khác pattern nào', bay: 'Câu bẫy' };
const KIND_ORDER = Object.keys(KINDS);
for (const d of DATA.patterns) for (const v of d.viva) v.core = !!v.kind;
for (const d of DATA.patterns) d.viva = [...d.viva.filter(v => v.kind).sort((a, b) => KIND_ORDER.indexOf(a.kind) - KIND_ORDER.indexOf(b.kind)), ...d.viva.filter(v => !v.kind)];
const stepKey = (id, st, i) => `${id}-${st}-${i}`;
const hrefOf = (id, st = 1, i = 1) => `#${id}-${st}-${i}`;

const reveal = (label, body, cls = '') => h('details', { cls: 'reveal ' + cls }, h('summary', {}, label), body);
const more = (label, ...body) => h('details', { cls: 'reveal' }, h('summary', {}, label), body);
const rowsTable = (head, rows, cls) => h('div', { cls: 'tablewrap' }, h('table', { cls }, h('thead', {}, h('tr', {}, head.map(c => h('th', {}, c)))), h('tbody', {}, rows.map(r => h('tr', {}, r.map((c, i) => h('td', { 'data-h': head[i] }, span(c))))))));
const recallBox = list => h('div', { cls: 'recall' }, h('h3', {}, 'Tự trả lời trước khi mở đáp án'), list.map(([q, a]) => h('div', { cls: 'rq' }, p(q, 'question'), reveal('Xem đáp án', p(a)))));
const bullets = (list, cls = '') => h('ul', { cls: 'list ' + cls }, list.map(t => h('li', {}, span(t))));
function cites(list, d) {
  return h('details', { cls: 'cites' }, h('summary', {}, `Nguồn (${list.length})`), h('ul', {}, list.map(c => {
    if (c.hf) return h('li', {}, `Head First Design Patterns, trang ${c.hf}`, c.note && `: ${c.note}`);
    if (c.rp) return h('li', {}, `Báo cáo đồ án, mục ${c.rp}`, c.note && `: ${c.note}`);
    const sn = d.snippets[c.s]; return h('li', {}, h('a', { href: permalink(sn), target: '_blank', rel: 'noopener' }, `${sn.file}:${c.at || sn.start}`), c.note && `: ${c.note}`);
  })));
}

// Các cặp hay nhầm của một pattern, luôn xếp pattern đang học ở cột trước.
const flip = c => ({ a: c.b, b: c.a, same: c.same, rows: c.rows.map(([k, x, y]) => [k, y, x]), ask: { q: c.ask.q, a: c.ask.b, b: c.ask.a }, name: c.name });
const pairsOf = id => G.compare.pairs.filter(c => c.a === id || c.b === id).map(c => c.a === id ? c : flip(c));
const pairOf = (a, b) => pairsOf(a).find(c => c.b === b);
const sideName = (c, k) => PATTERN[c[k]]?.name || c.name;
const askText = c => `${c.ask.q} **${sideName(c, 'a')}:** ${low(c.ask.a)} **${sideName(c, 'b')}:** ${low(c.ask.b)}`;
function vsTable(a, b, rows, ask) {
  const cell = (t, k, cls) => h('td', { cls }, h('small', { cls: 'who', 'aria-hidden': 'true' }, k ? b : a), span(t));
  return h('table', { cls: 'vs2' }, h('thead', {}, h('tr', {}, h('td'), h('th', { scope: 'col' }, a), h('th', { scope: 'col' }, b))),
    h('tbody', {}, rows.map(([t, x, y]) => h('tr', {}, h('th', { scope: 'row' }, t), cell(x, 0), cell(y, 1))),
      ask && [h('tr', { cls: 'askrow q' }, h('td', { colspan: 3 }, h('strong', {}, 'Hỏi để phân biệt: '), span(ask.q))), h('tr', { cls: 'askrow' }, h('th', { scope: 'row' }, 'Trả lời'), cell(ask.a, 0), cell(ask.b, 1))]));
}
// Cặp cùng thuộc chín pattern thì có thêm dòng “Trong game”.
function comparison(c) {
  const g = G.compare.game, rows = g[c.a] && g[c.b] ? [...c.rows, ['Trong game', g[c.a], g[c.b]]] : c.rows;
  return [p('**Giống nhau:** ' + c.same), vsTable(sideName(c, 'a'), sideName(c, 'b'), rows, c.ask)];
}

const STEP = {
  '1-1': d => [h('ol', { cls: 'scenes' }, d.easy.life.scenes.map(x => h('li', {}, h('h3', {}, x.h), p(x.t)))), quickAsk(d.easy.life.ask)],
  '1-2': d => [p('Vẫn chuyện đó, viết thành code. Chỉ cần nhìn dòng tô sáng.'), gistPair(d.easy.gist, d.name)],
  '1-3': d => [castPic(d.easy.cast)],
  '1-4': d => { const w = d.easy.when; return [h('p', { cls: 'askline' }, h('strong', {}, 'Tự hỏi: '), span(d.ask)), h('h3', {}, 'Dấu hiệu nên dùng'), bullets(w.signs), h('h3', {}, 'Vì sao dùng'), p(w.why),
    h('div', { cls: 'two' }, h('div', {}, h('h3', {}, 'Được'), bullets(w.pros, 'good')), h('div', {}, h('h3', {}, 'Mất'), bullets(w.cons, 'bad'))), h('h3', {}, 'Khi nào không cần'), p(w.not)]; },
  '1-5': d => { const main = pairOf(d.id, d.easy.versus), rest = pairsOf(d.id).filter(c => c.b !== main.b), name = c => sideName(c, 'b');
    return [comparison(main), rest.length ? more(`Còn dễ nhầm với ${rest.map(name).join(', ')}`, rest.map(c => h('section', { cls: 'vsmore' }, h('h3', {}, `${d.name} và ${name(c)}`), comparison(c)))) : '']; },
  '1-6': d => [recallBox(d.stage1.recall), feynman(d)],

  '2-1': d => { const g = d.stage2, e = d.easy.game; return [p(e.plain, 'lead'), g.image && h('figure', { cls: 'shot' }, h('img', { src: DATA.images[g.image.file], alt: g.image.alt, loading: 'lazy' }), h('figcaption', { html: md(g.image.cap) })),
    h('h3', {}, 'Vẫn là câu chuyện cũ, đổi tên'), rowsTable(['Trong chuyện', 'Trong game'], e.bridge.map(r => [r[0], r[2]]), 'pairs'),
    h('p', { cls: 'levelline' }, h('span', { cls: 'tag lv' }, d.level), ` theo báo cáo, mục ${d.report}`)]; },
  '2-2': d => [mountSim(d.id)],
  '2-3': d => { const g = d.stage2, e = d.easy.game; return [h('dl', { cls: 'three-lines' }, h('dt', {}, 'Dùng để làm gì'), h('dd', {}, span(e.good)), h('dt', {}, 'Không dùng thì sao'), h('dd', {}, span(e.bad)), h('dt', {}, 'Điểm yếu nên tự nói trước'), h('dd', {}, span(e.weak))),
    recallBox(g.recall), h('p', { cls: 'soft' }, 'Muốn xem code thật hoặc chỗ báo cáo lệch với code thì mở ', h('a', { href: hrefOf(d.id, 4, 6) }, 'Đào sâu'), '. Không bắt buộc.')]; },

  '4-1': d => [p('Sơ đồ này vẽ lại câu chuyện bằng class. Mỗi ô là một class, mỗi mũi tên là “ai biết ai”. Bấm **Tiếp** để thêm từng ô.'), drawUml(d.stage1.uml, { grow: true }), h('h3', {}, 'Ghép chuyện với tên trong pattern'), rowsTable(['Trong chuyện', 'Việc của nó', 'Tên gọi trong pattern'], d.easy.life.map, 'vs three')],
  '4-2': d => [drawSeq(d.stage1.seq, d.snippets)],
  '4-3': d => [p('Bản đầy đủ, chạy được, của hai đoạn code ở bước Trước và sau.'), codeWalk(d.easy.before, 'Cách làm cũ'), h('h3', {}, 'Cách này vướng ở đâu?'), bullets(d.stage1.problem.pains, 'bad'), h('h3', {}, 'Các bước sửa'), h('ol', { cls: 'list num' }, d.stage1.idea.map(t => h('li', {}, span(t)))), codeWalk(d.easy.after, 'Sau khi áp dụng ' + d.name), p(d.stage1.afterNote, 'note'),
    more('Một ví dụ khác ngoài đời', [p(d.stage1.analogy.text), rowsTable(['Ngoài đời', 'Trong pattern'], d.stage1.analogy.map, 'pairs')]), more('Cùng ví dụ, viết sát với sách hơn', sketch(d.stage1.after))],
  '4-4': d => [h('div', { cls: 'tablewrap' }, h('table', { cls: 'roles' }, h('thead', {}, h('tr', {}, h('th', {}, 'Vai trò'), h('th', {}, 'Class trong game'), h('th', {}, 'Nhiệm vụ'))), h('tbody', {}, d.stage2.roles.map(r => h('tr', {}, h('td', {}, r.role), h('td', {}, h('code', {}, r.cls), h('small', {}, r.file.replace(/^game\/scripts\//, ''))), h('td', {}, span(r.duty))))))), drawUml(d.stage2.uml, { grow: true, order: d.stage2.roles.map(r => r.cls) })],
  '4-5': d => [drawSeq(d.stage2.seq, d.snippets)],
  '4-6': d => [h('p', {}, 'Code thật của game, viết bằng GDScript. Dưới những dòng quan trọng là lời dịch sang tiếng Việt. Dòng nào không có lời dịch là việc phụ, bạn bỏ qua được. Chưa quen cú pháp thì xem ', h('a', { href: '#nen-tang-8' }, 'bài Đọc code game'), ' trước.'),
    d.stage2.walk.map(w => h('section', { cls: 'walk' }, p(w.text), source(d.snippets[w.s], { notes: [...(d.easy.game.read[w.s] || []), ...(w.notes || [])] })))],
  '4-7': d => { const g = d.stage2; return [
    g.drift?.length ? [h('h3', {}, `Báo cáo và code hiện tại lệch nhau (${g.drift.length} chỗ)`), h('ul', { cls: 'list' }, g.drift.map(x => h('li', {}, span(x.t), x.s && [' ', h('a', { href: permalink(d.snippets[x.s]), target: '_blank', rel: 'noopener' }, 'Xem code')])))] : '',
    h('h3', {}, `Vì sao là ${d.name}?`), p(g.feature), p(g.why), h('h3', {}, 'Lợi ích trong game'), bullets(g.benefits, 'good'), h('h3', {}, 'Nếu không dùng'), p(g.without), g.withoutCode && sketch(g.withoutCode), h('h3', {}, 'Hạn chế trong game'), bullets(g.limits, 'bad'),
    h('div', { cls: 'two' }, h('div', {}, h('h3', {}, 'Được, nói chung'), bullets(d.stage1.pros, 'good')), h('div', {}, h('h3', {}, 'Mất, nói chung'), bullets(d.stage1.cons, 'bad'))), p('**Khi nào không nên dùng:** ' + d.stage1.avoid),
    h('h3', {}, 'Nguyên lý đứng sau'), h('dl', { cls: 'principles' }, d.stage1.principles.map(([a, b]) => [h('dt', {}, span(a)), h('dd', {}, span(b))])), cites([...d.stage1.cite, ...g.cite], d)]; },

  '3-1': (d, go) => [session(d.cards.slice(), { onExit: ['Sang trắc nghiệm', () => go(hrefOf(d.id, 3, 2))] })],
  '3-2': (d, go) => [scoped(d.quiz, 'câu', core => session(core, { onExit: ['Sang tập nói', () => go(hrefOf(d.id, 3, 3))] }))],
  '3-3': (d, go) => [p('Bốn câu thầy cô hay hỏi nhất: là gì, vì sao dùng, dùng ở đâu, khác pattern nào. Điền từ khóa vào khung, đọc to, rồi giấu từ khóa và tự nói lại.'), sayFrames(d, () => go(hrefOf(d.id, 3, 4)))],
  '3-4': (d, go) => [scoped(d.viva, 'câu', core => session(core, { onExit: ['Xem cheat sheet', () => go(hrefOf(d.id, 3, 5))] }))],
  '3-5': d => [cheatCard(d), h('div', { cls: 'row' }, h('a', { cls: 'btn', href: '#cheat-sheet' }, 'Cheat sheet của cả 9 pattern'))],
};
// Làm câu cốt lõi trước; muốn thêm thì mở hết.
function scoped(list, unit, make) {
  const box = h('div'), core = list.filter(x => x.core);
  const draw = all => { box.replaceChildren(h('div', { cls: 'segs' }, [[false, `${core.length} ${unit} cốt lõi`], [true, `Tất cả ${list.length} ${unit}`]].map(([v, t]) => h('button', { type: 'button', cls: 'seg', 'aria-pressed': String(v === all), onclick: () => draw(v) }, t))), make(all ? [...core, ...list.filter(x => !x.core)] : core.slice())); };
  draw(false);
  return box;
}
function feynman(d) {
  const f = d.stage1.feynman, box = answerBox('Lời giải thích của bạn', 4), out = h('div');
  box.ta.value = S.notes[d.id] || '';
  box.ta.addEventListener('input', () => { S.notes[d.id] = box.ta.value.slice(0, 2000); clearTimeout(feynman.t); feynman.t = setTimeout(save, 800); });
  return h('div', { cls: 'recall' }, h('h3', {}, 'Giảng lại cho người khác'), p(f.q, 'question'), d.easy.start && p('Bí thì mở đầu thế này: “' + d.easy.start + '”', 'soft'), box.el, btn('Kiểm tra lời giải thích', () => {
    box.end(); if (box.ta.value.trim().split(/\s+/).length < 8) { toast('Viết ít nhất một hai câu đã nhé.'); box.ta.focus(); return; }
    out.replaceChildren(resultView(f, Grader.grade(f, box.ta.value)), reveal('Một cách giải thích khác', p(f.model)));
  }, 'primary'), out);
}
function cheatCard(d) {
  const c = d.cheat;
  return h('article', { cls: 'cheat' }, h('header', {}, h('h3', {}, d.name), h('span', { cls: 'tag lv' }, d.level)), p(d.one), h('dl', {},
    h('dt', {}, 'Vì sao dùng'), h('dd', {}, span(d.easy.when.why)), h('dt', {}, 'Dùng ở đâu'), h('dd', {}, span(c.say)), h('dt', {}, 'Khác ' + PATTERN[d.easy.versus].name), h('dd', {}, span(askText(pairOf(d.id, d.easy.versus)))), h('dt', {}, 'Tự nhận trước'), h('dd', {}, span(d.easy.game.weak)), h('dt', {}, 'Câu bẫy'), h('dd', {}, span(c.trap))),
    more('Chi tiết nên nhớ nếu bị hỏi sâu', [bullets(c.keys), p('**Hạn chế nói đầy đủ:** ' + c.admit)]));
}
