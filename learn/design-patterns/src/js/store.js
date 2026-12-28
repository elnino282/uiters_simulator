// Tiến độ của người học: lưu trong trình duyệt, và (khi mở trên claude.ai) thêm một bản riêng tư để học tiếp trên máy khác.
const KEY = 'van-dap-9-pattern-v1';
const FRESH = () => ({ v: 2, rev: 0, spent: 0, since: null, step: {}, done: {}, items: {}, viva: {}, exams: [], draft: null, notes: {}, theme: null });
let S = FRESH();
let remote = null, remoteTimer = 0, remoteBusy = false, storageOk = true;
const listeners = new Set();

function loadLocal() {
  try { const raw = localStorage.getItem(KEY); if (raw) S = adopt(JSON.parse(raw)); } catch { storageOk = false; }
}
// Bản 1 có 7 bước ở chặng một và 6 bước ở chặng hai. Bản 2 gộp lại còn 6 và 3: bước mới → bước cũ tương ứng.
const FROM_V1 = { '1-1': '1-1', '1-2': '1-3', '1-3': '1-4', '1-4': '1-6', '1-5': '1-6', '1-6': '1-7', '2-1': '2-1', '2-2': '2-2', '2-3': '2-6' };
function fromV1(x) {
  const done = {}, step = {};
  for (const [k, t] of Object.entries(x.done || {})) if (!/-[12]-\d$/.test(k)) done[k] = t; // chặng ba, bài nền tảng và các mục lộ trình giữ nguyên
  for (const [k, t] of Object.entries(x.done || {})) for (const [now, old] of Object.entries(FROM_V1)) if (k.endsWith('-' + old) && !k.startsWith('base-')) done[k.slice(0, -old.length) + now] = t;
  for (const [id, at] of Object.entries(x.step || {})) { const [st, i] = at, hit = st < 3 && Object.entries(FROM_V1).find(([, old]) => old === `${st}-${i}`); step[id] = st > 2 ? at : hit ? hit[0].split('-').map(Number) : st === 1 ? [1, i < 4 ? 2 : 4] : [2, 3]; }
  return { ...x, v: 2, done, step };
}
function adopt(x) {
  if (x && typeof x === 'object' && x.v === 1) x = fromV1(x);
  const ok = x && typeof x === 'object' && x.v === 2;
  if (!ok) return FRESH();
  const f = FRESH();
  for (const k of Object.keys(f)) if (x[k] !== undefined && (f[k] === null || typeof x[k] === typeof f[k])) f[k] = x[k];
  return f;
}
function save() {
  S.rev = Date.now();
  try { localStorage.setItem(KEY, JSON.stringify(S)); } catch { storageOk = false; }
  if (remote) { clearTimeout(remoteTimer); remoteTimer = setTimeout(pushRemote, 2500); }
  listeners.forEach(f => f());
}
async function pushRemote() {
  if (remoteBusy) { remoteTimer = setTimeout(pushRemote, 2000); return; }
  remoteBusy = true;
  try { await remote.set({ json: JSON.stringify(S), rev: S.rev }); } catch { /* bản trong trình duyệt vẫn còn */ }
  remoteBusy = false;
}
async function connectRemote(onNewer) {
  const [db, user] = await Promise.all([capability('db'), capability('user')]);
  if (!db || !user) return;
  try {
    const id = await user.id();
    const doc = db.doc('data/users/' + id);
    const snap = await doc.get();
    if (!snap.exists && snap.metadata?.fromCache) return; // chưa chắc là chưa có gì: đừng ghi đè
    if (snap.exists && snap.data().rev > S.rev) { S = adopt(JSON.parse(snap.data().json)); try { localStorage.setItem(KEY, JSON.stringify(S)); } catch {} onNewer(); }
    remote = doc;
  } catch { /* không có quyền hoặc mất mạng: chỉ dùng bản trong trình duyệt */ }
}
const caps = {};
function capability(name) {
  if (!window.claude?.use) return Promise.resolve(null);
  return caps[name] ||= window.claude.use(name).catch(() => null);
}

// --- đồng hồ 6 giờ ---
const elapsed = () => S.spent + (S.since ? Date.now() - S.since : 0);
function toggleTimer(on = !S.since) {
  if (on && !S.since) S.since = Date.now();
  else if (!on && S.since) { S.spent = elapsed(); S.since = null; }
  save();
}

// --- trả lời ---
// `amend`: chấm lại cùng một lần trả lời (tick thêm ý, nhờ Claude chấm), không tính thành một lần ôn mới.
const before = {};
function record(id, grade, amend) {
  if (!amend) before[id] = S.items[id];
  S.items[id] = Scheduler.answer(before[id], clamp(grade, 0, 1), Date.now());
  save();
}
function recordViva(id, score, missing, amend) {
  const n = (S.viva[id]?.n || 0) + (amend ? 0 : 1);
  S.viva[id] = { last: score, n, missing };
  record(id, score / 10, amend);
}
const markDone = key => { if (!S.done[key]) { S.done[key] = Date.now(); save(); } };
