// Kiểm tra nội dung rồi ghép thành một file HTML duy nhất.
//   node build.mjs                 kiểm tra tất cả và tạo dist/index.html
//   node build.mjs --check <id>    chỉ kiểm tra một pattern
// BOOK_TXT=<file> (tùy chọn): bản chữ của giáo trình, mỗi trang mở đầu bằng "===== PDF PAGE n =====", để đối chiếu số trang.
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { execSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import COMPARE from './content/compare.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '../..');
const ORDER = ['strategy', 'template-method', 'state', 'observer', 'mediator', 'facade', 'command', 'memento', 'builder'];
const KINDS = ['la-gi', 'vi-sao', 'o-dau', 'khac', 'bay'];
const PREFIX = { strategy: 'str', 'template-method': 'tpl', state: 'sta', observer: 'obs', mediator: 'med', facade: 'fac', command: 'cmd', memento: 'mem', builder: 'bld' };
const COMMIT = execSync('git log -1 --format=%H -- game', { cwd: ROOT }).toString().trim();
const only = process.argv[2] === '--check' ? process.argv[3] : null;

const ctx = { module: { exports: {} } };
vm.runInNewContext(fs.readFileSync(path.join(HERE, 'src/js/grader.js'), 'utf8'), ctx);
const Grader = ctx.module.exports;

const errors = [], warns = [];
const files = new Map();
const lines = f => { if (!files.has(f)) { const p = path.join(ROOT, f); files.set(f, fs.existsSync(p) ? fs.readFileSync(p, 'utf8').split('\n') : null); } return files.get(f); };
const gameText = execSync("git ls-files 'game/scripts/*.gd' 'game/tests/*.gd'", { cwd: ROOT }).toString().trim().split('\n').map(f => fs.readFileSync(path.join(ROOT, f), 'utf8')).join('\n');

let book = null;
if (process.env.BOOK_TXT) {
  const parts = fs.readFileSync(process.env.BOOK_TXT, 'utf8').split(/\n===== PDF PAGE (\d+) =====\n/).slice(1);
  book = {};
  for (let i = 0; i < parts.length; i += 2) book[+parts[i]] = Grader.norm(parts[i + 1].replace(/ﬁ ?/g, 'fi').replace(/ﬂ ?/g, 'fl'));
}

function checkCite(where, c, d) {
  if (c.hf) { if (book && !book[c.hf + 38]?.includes(Grader.norm(c.key).trim())) errors.push(`${where}: trang ${c.hf} của Head First không có "${c.key}"`); }
  else if (c.s) { if (!d.snippets[c.s]) errors.push(`${where}: snippet "${c.s}" không tồn tại`); }
  else if (!c.rp) errors.push(`${where}: trích dẫn lạ ${JSON.stringify(c)}`);
}

function checkUml(where, u, game) {
  const byId = Object.fromEntries(u.nodes.map(n => [n.id, n]));
  if (u.nodes.length > 7) errors.push(`${where}: quá 7 nút`);
  const cells = new Set();
  for (const n of u.nodes) {
    const cell = n.x + ',' + n.y; if (cells.has(cell)) errors.push(`${where}: hai nút cùng ô ${cell}`); cells.add(cell);
    if (!n.tip) errors.push(`${where}.${n.id}: thiếu tip`);
    if (n.x > 3 || n.y > 3) errors.push(`${where}.${n.id}: ngoài lưới 4×4`);
    if ((n.members || []).length > 5) errors.push(`${where}.${n.id}: quá 5 member`);
    for (const m of n.members || []) if (m.length > 32) errors.push(`${where}.${n.id}: member dài quá 32 ký tự: ${m}`);
    if (!game) continue;
    if (!n.file) { if (!n.engine) errors.push(`${where}.${n.id}: thiếu file (hoặc engine: true nếu là class của Godot)`); continue; }
    const src = lines(n.file); if (!src) { errors.push(`${where}.${n.id}: không có file ${n.file}`); continue; }
    const text = src.join('\n');
    if (!text.includes(n.name.split(' ')[0].split('.').pop()) && !n.alias) errors.push(`${where}.${n.id}: ${n.file} không nhắc tới ${n.name}`);
    for (const m of n.members || []) { const id = (m.match(/[A-Za-z_]\w*/) || [])[0]; if (id && !new RegExp('\\b' + id + '\\b').test(text)) errors.push(`${where}.${n.id}: "${id}" không có trong ${n.file}`); }
  }
  for (const e of u.edges) {
    if (!byId[e.from] || !byId[e.to]) { errors.push(`${where}: cạnh ${e.from}→${e.to} trỏ tới nút không có`); continue; }
    if (!['inherit', 'realize', 'assoc', 'depend', 'aggregate', 'compose'].includes(e.kind)) errors.push(`${where}: kind lạ ${e.kind}`);
    if (!e.tip) errors.push(`${where}: cạnh ${e.from}→${e.to} thiếu tip`);
    const a = byId[e.from], b = byId[e.to];
    for (const n of u.nodes) {
      if (n === a || n === b) continue;
      const len2 = (b.x - a.x) ** 2 + (b.y - a.y) ** 2, t = ((n.x - a.x) * (b.x - a.x) + (n.y - a.y) * (b.y - a.y)) / len2;
      if (t > 0 && t < 1 && Math.hypot(a.x + t * (b.x - a.x) - n.x, a.y + t * (b.y - a.y) - n.y) < 0.3) errors.push(`${where}: cạnh ${e.from}→${e.to} đi xuyên qua nút ${n.id}`);
    }
  }
}

function checkSeq(where, q, d) {
  const ids = new Set(q.actors.map(a => a.id));
  if (q.actors.length > 5 || q.steps.length > 9) errors.push(`${where}: quá nhiều actor hoặc bước`);
  q.steps.forEach((s, i) => {
    if (!ids.has(s.from) || !ids.has(s.to)) errors.push(`${where}[${i}]: actor không có`);
    if (!s.text) errors.push(`${where}[${i}]: thiếu text`);
    if (s.msg.length > 36) errors.push(`${where}[${i}]: msg dài quá: ${s.msg}`);
    if (s.code) { const sn = d.snippets[s.code.s]; if (!sn) errors.push(`${where}[${i}]: snippet ${s.code.s} không có`); else if (s.code.a < sn.start || s.code.b > sn.end || s.code.a > s.code.b) errors.push(`${where}[${i}]: dòng ${s.code.a}–${s.code.b} ngoài snippet ${s.code.s}`); }
  });
}

function checkRubric(where, v) {
  if (v.points.reduce((s, p) => s + p.w, 0) !== 10) errors.push(`${where}: tổng w khác 10`);
  for (const p of v.points) if (!p.any?.length || !p.label || !p.hint) errors.push(`${where}.${p.id}: thiếu any/label/hint`);
  if (v.kind === 'khac' && !(v.swap && v.sides?.length === 2 && v.sides.every(s => s.name?.length && s.says?.length >= 4))) errors.push(`${where}: câu so sánh cần sides (hai bên, mỗi bên từ 4 cách nói) và swap`);
  const g = Grader.grade(v, v.model);
  if (g.score < 9) errors.push(`${where}: câu mẫu tự chấm được ${g.score}/10, thiếu ý: ${g.points.filter(p => !p.hit).map(p => p.id)}${g.wrong.length ? ' và dính wrong' : ''}`);
}

export function check(d) {
  const w = d.id, pre = PREFIX[d.id] + '-';
  const seen = new Set();
  const id = x => { if (!x.id?.startsWith(pre)) errors.push(`${w}: id "${x.id}" phải bắt đầu bằng ${pre}`); if (seen.has(x.id)) errors.push(`${w}: trùng id ${x.id}`); seen.add(x.id); };
  for (const [k, s] of Object.entries(d.snippets)) {
    const src = lines(s.file); if (!src) { errors.push(`${w}.snippets.${k}: không có file ${s.file}`); continue; }
    if (!(src[s.start - 1] || '').includes(s.has)) errors.push(`${w}.snippets.${k}: dòng ${s.start} của ${s.file} không chứa "${s.has}" mà là "${(src[s.start - 1] || '').trim()}"`);
    if (s.end - s.start > 30) errors.push(`${w}.snippets.${k}: dài hơn 31 dòng`);
    s.code = src.slice(s.start - 1, s.end).join('\n');
  }
  checkUml(w + '.stage1.uml', d.stage1.uml, false); checkUml(w + '.stage2.uml', d.stage2.uml, true);
  checkSeq(w + '.stage1.seq', d.stage1.seq, d); checkSeq(w + '.stage2.seq', d.stage2.seq, d);
  for (const c of [...d.stage1.cite, ...d.stage2.cite]) checkCite(w + '.cite', c, d);
  for (const r of d.stage2.roles) { const src = lines(r.file); if (!src) errors.push(`${w}.roles: không có file ${r.file}`); else if (!r.alias && !src.join('\n').includes(r.cls)) errors.push(`${w}.roles: ${r.cls} không có trong ${r.file}`); }
  for (const x of d.stage2.walk) { const s = d.snippets[x.s]; if (!s) { errors.push(`${w}.walk: snippet ${x.s} không có`); continue; } for (const n of x.notes || []) if (n.line < s.start || n.line > s.end || !lines(s.file)[n.line - 1].includes(n.has)) errors.push(`${w}.walk.${x.s}: dòng ${n.line} không chứa "${n.has}"`); }
  for (const x of d.stage2.drift || []) if (x.s && !d.snippets[x.s]) errors.push(`${w}.drift: snippet ${x.s} không có`);
  if (d.stage2.image && !fs.existsSync(path.join(HERE, 'assets', d.stage2.image.file))) errors.push(`${w}: thiếu ảnh assets/${d.stage2.image.file}`);
  checkRubric(w + '.feynman', d.stage1.feynman);
  if (d.quiz.length !== 10) errors.push(`${w}: cần 10 câu quiz, có ${d.quiz.length}`);
  const at = [0, 0, 0, 0];
  for (const q of d.quiz) {
    id(q); const ok = q.options.filter(o => o.ok); if (ok.length !== 1) errors.push(`${q.id}: cần đúng một đáp án`);
    if (q.options.some(o => !o.why)) errors.push(`${q.id}: có lựa chọn thiếu why`);
    if (q.s && !d.snippets[q.s]) errors.push(`${q.id}: snippet ${q.s} không có`);
    at[q.options.findIndex(o => o.ok)]++;
    const L = q.options.map(o => o.t.length), okL = ok[0]?.t.length; if (okL > 1.6 * Math.max(...q.options.filter(o => !o.ok).map(o => o.t.length))) warns.push(`${q.id}: đáp án đúng dài hơn hẳn (${okL} so với ${L})`);
  }
  if (Math.max(...at) > 5) warns.push(`${w}: đáp án đúng dồn vào một vị trí ${at}`);
  if (d.quiz.filter(q => q.s).length < 3) errors.push(`${w}: cần ít nhất 3 câu quiz đọc code`);
  if (d.quiz.filter(q => q.core).length !== 5) errors.push(`${w}: cần đúng 5 câu quiz core`);
  if (d.cards.length !== 8) errors.push(`${w}: cần 8 thẻ`); d.cards.forEach(id);
  if (d.quiz.some(q => q.core && q.s)) errors.push(`${w}: câu quiz core không được bắt đọc code`);
  if (d.viva.length !== 9) errors.push(`${w}: cần 9 câu vấn đáp`);
  for (const k of KINDS) if (d.viva.filter(v => v.kind === k).length !== 1) errors.push(`${w}: cần đúng một câu viva kind '${k}'`);
  if (d.viva.some(v => v.core || (v.kind && !KINDS.includes(v.kind)))) errors.push(`${w}: viva dùng kind (${KINDS}), không dùng core`);
  for (const v of d.viva) {
    id(v); checkRubric(v.id, v); if (v.s && !d.snippets[v.s]) errors.push(`${v.id}: snippet ${v.s} không có`);
    if (!v.follow?.length) errors.push(`${v.id}: thiếu follow`);
    (v.follow || []).forEach((f, i) => { checkRubric(`${v.id}.follow[${i}]`, f); if (f.miss && !v.points.some(p => p.id === f.miss)) errors.push(`${v.id}.follow[${i}]: miss "${f.miss}" không phải id của points`); });
    const n = v.model.split(/\s+/).length; if (n < 45 || n > 130) warns.push(`${v.id}: model ${n} từ (nên 60–110)`);
  }
  // Mọi định danh trong `…` ở phần game phải có thật trong code (trừ code phác họa).
  const scan = JSON.stringify({ a: { ...d.stage2, withoutCode: '' }, q: d.quiz.filter(q => q.stage === 2), c: d.cards.filter(c => c.stage === 2), v: d.viva.filter(v => v.level !== 'co-ban'), h: d.cheat });
  const theory = JSON.stringify(d.stage1) + JSON.stringify(d.quiz) + (d.allow || []).join(' ');
  for (const [, code] of scan.matchAll(/`([^`]+)`/g)) for (const [t] of code.matchAll(/[A-Za-z_][A-Za-z0-9_]{3,}/g))
    if (!new RegExp('\\b' + t + '\\b').test(gameText) && !new RegExp('\\b' + t + '\\b').test(d.stage1.after + d.stage1.before) && !(d.allow || []).includes(t)) warns.push(`${w}: định danh \`${t}\` không có trong code game`);
}

// Lớp cho người mới (content/easy): đoạn code có đủ dòng được trỏ tới, tên khớp với sơ đồ, code game có thật.
function checkWalk(where, w, needRun = true) {
  const raw = w.code.split('\n'), at = (t, from = 0) => raw.findIndex((l, i) => i >= from && l.includes(t));
  if (raw.length > 48) errors.push(`${where}: code dài ${raw.length} dòng (tối đa 48)`);
  for (const l of raw) if (l.length > 60) errors.push(`${where}: dòng code dài quá 60 ký tự: ${l}`);
  if (needRun && !w.run?.length) errors.push(`${where}: thiếu run`);
  for (const s of [...(w.read || []), ...(w.run || [])]) {
    const a = at(s.at); if (a < 0) errors.push(`${where}: code không có "${s.at}"`);
    else if (s.to && at(s.to, a) < 0) errors.push(`${where}: sau "${s.at}" không có "${s.to}"`);
    if (!s.say) errors.push(`${where}: bước "${s.at}" thiếu say`);
    if (s.say.split(/\s+/).length > 45) warns.push(`${where}: lời dẫn dài ${s.say.split(/\s+/).length} từ: ${s.say.slice(0, 50)}…`);
  }
}
function checkQuestion(where, q) {
  if (q.options.filter(o => o.ok).length !== 1) errors.push(`${where}: cần đúng một đáp án`);
  if (q.options.some(o => !o.why)) errors.push(`${where}: có lựa chọn thiếu why`);
}
function checkNotes(where, sn, notes) {
  for (const n of notes) if (n.line < sn.start || n.line > sn.end || !lines(sn.file)[n.line - 1].includes(n.has)) errors.push(`${where}: dòng ${n.line} không chứa "${n.has}"`);
}
// Đường chính phải ngắn. Đếm chữ người học thấy sẵn, không tính câu hỏi và phần gập.
const words = (...x) => x.flat(9).join(' ').split(/\s+/).filter(Boolean).length;
function checkShort(where, max, ...x) { const n = words(...x); if (n > max) errors.push(`${where}: ${n} từ, tối đa ${max}`); }
function checkGist(where, g, full) {
  const squash = t => t.replace(/\s+/g, ' ').trim(), src = full.code.split('\n').map(squash), all = squash(full.code), raw = g.code.split('\n');
  if (raw.length > 12) errors.push(`${where}: ${raw.length} dòng, tối đa 12`);
  // `{ … }` thay cho thân hàm dài, dòng `…` là chỗ lược bớt.
  for (const l of raw) { if (l.length > 54) errors.push(`${where}: dòng dài quá 54 ký tự: ${l}`); const t = squash(l.replace(/\/\/.*$/, '').replace(/ … \}$/, '')); if (t && t !== '…' && !src.some(s => s.includes(t)) && !all.includes(t)) errors.push(`${where}: dòng không có trong code đầy đủ: ${l}`); }
  for (const t of g.hot || []) if (!g.code.includes(t)) errors.push(`${where}: hot "${t}" không có trong code`);
  const n = raw.filter(l => g.hot.some(t => l.includes(t))).length; if (n < 1 || n > 4) errors.push(`${where}: tô sáng ${n} dòng, cần 1–4`);
}
// Bảng so sánh: ô nào cũng ngắn để nhìn một lần là hiểu.
function checkCompare() {
  const seen = new Set();
  for (const c of COMPARE.pairs) {
    const w = `compare.${c.a}–${c.b}`, key = [c.a, c.b].sort().join(); if (seen.has(key)) errors.push(`${w}: viết hai lần`); seen.add(key);
    if (!ORDER.includes(c.a) || (!ORDER.includes(c.b) && !c.name)) errors.push(`${w}: a phải là một trong chín pattern, b ngoài chín pattern cần name`);
    checkShort(w + '.same', 28, c.same); if (c.rows.length < 3 || c.rows.length > 4) errors.push(`${w}: cần 3–4 dòng`);
    for (const r of c.rows) { if (r.length !== 3 || r.some(x => !x)) errors.push(`${w}: dòng "${r[0]}" thiếu ô`); checkShort(w + '.' + r[0], 20, r[1]); checkShort(w + '.' + r[0], 20, r[2]); }
    if (!c.ask?.q || !c.ask.a || !c.ask.b) errors.push(`${w}: ask cần q, a, b`); else for (const k of ['q', 'a', 'b']) checkShort(w + '.ask', 16, c.ask[k]);
  }
  for (const id of ORDER) if (!COMPARE.game[id]) errors.push(`compare.game: thiếu ${id}`); else checkShort('compare.game.' + id, 18, COMPARE.game[id]);
}
function checkMain(d) {
  const e = d.easy, w = d.id + '.easy', g = e.gist, c = e.cast, n = e.when, v = e.versus;
  for (const x of e.life.scenes) checkShort(w + '.life', 34, x.t);
  checkShort(w + '.life', 110, e.life.scenes.map(x => [x.h, x.t]));
  checkGist(w + '.gist.before', g.before, e.before); checkGist(w + '.gist.after', g.after, e.after);
  checkShort(w + '.gist.before.say', 32, g.before.say); checkShort(w + '.gist.after.say', 36, g.after.say); checkShort(w + '.gist.key', 28, g.key);
  if (c.boxes.length < 2 || c.boxes.length > 3 || c.links.length !== c.boxes.length - 1) errors.push(`${w}.cast: cần 2–3 ô và số lời nối ít hơn một`);
  for (const b of c.boxes) checkShort(w + '.cast', 20, b.does); for (const l of c.links) checkShort(w + '.cast.links', 4, l); checkShort(w + '.cast.note', 34, c.note);
  if (n.signs.length > 3 || n.pros.length > 2 || n.cons.length > 2) errors.push(`${w}.when: tối đa 3 dấu hiệu, 2 được, 2 mất`);
  checkShort(w + '.when', 140, n.signs, n.why, n.pros, n.cons, n.not);
  if (!COMPARE.pairs.some(x => [x.a, x.b].includes(d.id) && [x.a, x.b].includes(v))) errors.push(`${w}.versus: chưa có cặp ${d.id} – ${v} trong content/compare.mjs`);
  checkShort(w + '.game.plain', 48, e.game.plain); for (const k of ['good', 'bad', 'weak']) checkShort(`${w}.game.${k}`, 40, e.game[k]);
  if (e.game.bridge.length > 5) errors.push(`${w}.game.bridge: tối đa 5 dòng`);
}
function checkEasy(d) {
  const e = d.easy, w = d.id + '.easy';
  for (const k of ['short', 'life', 'before', 'after', 'gist', 'cast', 'when', 'versus', 'game', 'start', 'say']) if (!e[k]) { errors.push(`${w}: thiếu ${k}`); return; }
  checkMain(d);
  if (e.life.scenes.length < 2 || e.life.scenes.length > 3) errors.push(`${w}.life: cần 2–3 cảnh`);
  if ([...e.life.map, ...e.game.bridge].some(r => r.length !== 3)) errors.push(`${w}: bảng ghép cần 3 cột`);
  checkQuestion(w + '.life.ask', e.life.ask); checkWalk(w + '.before', e.before); checkWalk(w + '.after', e.after);
  for (const n of d.stage1.uml.nodes) if (!new RegExp('\\b' + n.name.split(/[ <.]/)[0] + '\\b').test(e.after.code) && n.role !== 'Client') errors.push(`${w}.after: sơ đồ lớp có ${n.name} nhưng code không có`);
  for (const [k, notes] of Object.entries(e.game.read)) { if (!d.stage2.walk.some(x => x.s === k)) errors.push(`${w}.game.read: ${k} không nằm trong stage2.walk`); else checkNotes(`${w}.game.read.${k}`, d.snippets[k], notes); }
  for (const x of d.stage2.walk) if (!e.game.read[x.s]?.length) errors.push(`${w}.game.read: thiếu lời dịch cho ${x.s}`);
  for (const k of ['plain', 'good', 'bad', 'weak']) if (!e.game[k]) errors.push(`${w}.game: thiếu ${k}`);
  if (e.say.map(f => d.viva.find(v => v.id === f.id)?.kind).join() !== KINDS.slice(0, 4).join()) errors.push(`${w}.say: phải là 4 câu theo thứ tự ${KINDS.slice(0, 4)}`);
  for (const f of e.say) {
    const v = d.viva.find(x => x.id === f.id), n = [...f.text.matchAll(/\[\[(.+?)\]\]/g)].map(m => m[1]); if (!v) continue;
    if (n.length < 3 || n.length > 7) errors.push(`${w}.say.${f.id}: cần 3–7 chỗ trống, có ${n.length}`);
    if (new Set([...n, ...(f.extra || [])]).size !== n.length + (f.extra || []).length) errors.push(`${w}.say.${f.id}: có từ trùng nhau`);
    const g = Grader.grade(v, f.text.replace(/\[\[|\]\]/g, '')); if (g.score < 7) errors.push(`${w}.say.${f.id}: nói theo khung chỉ được ${g.score}/10, thiếu ${g.points.filter(p => !p.hit).map(p => p.id)}${g.wrong.length ? ', dính wrong' : ''}`);
  }
  for (const [, code] of JSON.stringify(e.game).matchAll(/`([^`]+)`/g)) for (const [t] of code.matchAll(/[A-Za-z_][A-Za-z0-9_]{3,}/g)) if (!new RegExp('\\b' + t + '\\b').test(gameText + e.after.code + e.before.code) && !(d.allow || []).includes(t)) warns.push(`${w}: định danh \`${t}\` không có trong code game`);
}
function checkBase(g) {
  if (g.base.length !== 8) errors.push('base: cần 8 bài');
  const seen = new Set();
  g.base.forEach((b, i) => {
    const w = `base.${i + 1}`;
    if (!!b.optional !== i > 5) errors.push(`${w}: sáu bài đầu là bài chính, hai bài sau là đọc thêm`);
    if (b.walk) { checkWalk(w, b.walk); if (!b.gist) errors.push(`${w}: thiếu gist`); else { checkGist(w + '.gist', b.gist, b.walk); if (b.gist.points.length > 3) errors.push(`${w}.gist: tối đa 3 ý`); checkShort(w + '.gist.points', 65, b.gist.points); } } if (b.uml) checkUml(w + '.uml', b.uml, false);
    if (b.snippet) { const s = b.snippet, src = lines(s.file); if (!src?.[s.start - 1]?.includes(s.has)) errors.push(`${w}: snippet lệch dòng`); else { checkNotes(w, s, b.notes); s.code = src.slice(s.start - 1, s.end).join('\n'); } }
    for (const q of b.asks) { if (seen.has(q.id) || !q.id.startsWith('base-')) errors.push(`${w}: id ${q.id} trùng hoặc sai`); seen.add(q.id); checkQuestion(q.id, q); }
  });
  const words = g.terms.flatMap(t => [t.t, ...(t.also || [])].map(x => x.toLowerCase())); for (const x of words) if (words.indexOf(x) !== words.lastIndexOf(x)) errors.push(`terms: "${x}" có hai nghĩa`);
}

function checkGeneral(g) {
  const sum = g.plan.reduce((a, x) => a + x.min, 0);
  if (sum !== 360) errors.push(`general.plan: tổng ${sum} phút, cần 360`);
  for (const d of g.drill) for (const x of [d.a, ...d.vs]) if (!ORDER.includes(x)) errors.push(`${d.id}: pattern lạ ${x}`);
  for (const [a, b] of g.pairs) if (!ORDER.includes(a) || !ORDER.includes(b)) errors.push(`general.pairs: ${a}, ${b}`);
  if (g.matrix.map(m => m.id).join() !== ORDER.join()) errors.push('general.matrix: thiếu hoặc sai thứ tự pattern');
  for (const v of g.viva) { checkRubric(v.id, v); (v.follow || []).forEach((f, i) => checkRubric(`${v.id}.follow[${i}]`, f)); }
  for (const [, code] of JSON.stringify([g.matrix, g.drill, g.traps, g.compare]).matchAll(/`([^`]+)`/g)) for (const [t] of code.matchAll(/[A-Za-z_][A-Za-z0-9_]{3,}/g)) if (!g.allow.includes(t) && !new RegExp('\\b' + t + '\\b').test(gameText)) warns.push(`general: \`${t}\` không có trong code game`);
}

async function main() {
  const ids = only ? [only] : ORDER;
  const patterns = [];
  for (const id of ids) {
    const f = path.join(HERE, 'content', id + '.mjs');
    if (!fs.existsSync(f)) { errors.push(`thiếu content/${id}.mjs`); continue; }
    try { const d = structuredClone((await import(pathToFileURL(f) + '?t=' + Date.now())).default); d.easy = structuredClone((await import(pathToFileURL(path.join(HERE, 'content/easy', id + '.mjs')) + '?t=' + Date.now())).default); check(d); checkEasy(d); patterns.push(d); } catch (e) { errors.push(`${id}: ${e.stack.split('\n').slice(0, 3).join(' | ')}`); }
  }
  let general = null;
  if (!only) { general = structuredClone((await import(pathToFileURL(path.join(HERE, 'content/general.mjs')))).default); for (const k of ['base', 'terms']) general[k] = structuredClone((await import(pathToFileURL(path.join(HERE, 'content/easy', k + '.mjs')))).default); general.compare = COMPARE; checkGeneral(general); checkBase(general); }
  checkCompare();
  for (const w of [...new Set(warns)]) console.log('cảnh báo ', w);
  for (const e of errors) console.error('LỖI      ', e);
  if (!book) console.log('ghi chú   không có BOOK_TXT, bỏ qua bước đối chiếu số trang sách');
  if (errors.length) { console.error(`${errors.length} lỗi`); process.exitCode = 1; if (!process.argv.includes('--force')) return; }
  if (only) { console.log(`${only}: đạt`); return; }
  const { assemble } = await import('./src/assemble.mjs');
  await assemble({ HERE, COMMIT, patterns, general });
}
await main();
