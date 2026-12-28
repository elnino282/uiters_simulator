// Dựng DOM và vài tiện ích nhỏ. Mọi chuỗi từ người học đi qua textContent, không bao giờ qua innerHTML.
const SVG_NS = 'http://www.w3.org/2000/svg';

function h(tag, attrs, ...kids) {
  const el = document.createElement(tag);
  setAttrs(el, attrs);
  add(el, kids);
  return el;
}
function s(tag, attrs, ...kids) {
  const el = document.createElementNS(SVG_NS, tag);
  setAttrs(el, attrs);
  add(el, kids);
  return el;
}
function setAttrs(el, attrs) {
  for (const [k, v] of Object.entries(attrs || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'html') el.innerHTML = v; // chỉ dùng với nội dung của chính trang (đã escape trong md/highlight)
    else if (k === 'cls') el.setAttribute('class', v);
    else el.setAttribute(k, v === true ? '' : v);
  }
}
function add(el, kids) {
  for (const k of kids.flat(Infinity)) if (k != null && k !== false) el.append(k.nodeType ? k : String(k));
}
const esc = t => String(t).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
// `code` và **đậm** của nội dung soạn sẵn.
const md = t => esc(t).replace(/`([^`]+)`/g, '<code>$1</code>').replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
const p = (t, cls) => h('p', { html: md(t), cls });
const span = (t, cls) => h('span', { html: md(t), cls });
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const minutes = ms => Math.round(ms / 60000);
const clock = ms => { const t = Math.max(0, Math.floor(ms / 1000)); const hh = Math.floor(t / 3600), mm = Math.floor(t / 60) % 60, ss = t % 60; return (hh ? hh + ':' + String(mm).padStart(2, '0') : mm) + ':' + String(ss).padStart(2, '0'); };
const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

function shuffle(list, rnd = Math.random) {
  const a = list.slice();
  for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
  return a;
}

const ICONS = {
  play: 'M7 4.5v15l12-7.5z', pause: 'M7 5h3.5v14H7zM13.5 5H17v14h-3.5z', check: 'M4.5 12.5l5 5 10-11', x: 'M6 6l12 12M18 6L6 18',
  left: 'M14.5 5.5L8 12l6.5 6.5', right: 'M9.5 5.5L16 12l-6.5 6.5', menu: 'M4 7h16M4 12h16M4 17h16', mic: 'M12 4a2.5 2.5 0 0 0-2.5 2.5v5a2.5 2.5 0 0 0 5 0v-5A2.5 2.5 0 0 0 12 4zM6.5 11a5.5 5.5 0 0 0 11 0M12 16.5V20',
  speak: 'M5 9.5v5h3.5L13 18.5v-13L8.5 9.5zM16 9a4.5 4.5 0 0 1 0 6M18.5 6.5a8 8 0 0 1 0 11', theme: 'M12 4a8 8 0 1 0 8 8 6 6 0 0 1-8-8z', reset: 'M5 5v5h5M5.5 10A7.5 7.5 0 1 1 5 14', link: 'M10 14L20 4M13 4h7v7M18 14v6H4V6h6',
};
const FILLED = new Set(['play', 'pause']);
const icon = (name, size = 20) => s('svg', { viewBox: '0 0 24 24', width: size, height: size, 'aria-hidden': 'true', cls: 'ico' },
  s('path', { d: ICONS[name], fill: FILLED.has(name) ? 'currentColor' : 'none', stroke: FILLED.has(name) ? 'none' : 'currentColor', 'stroke-width': 1.8, 'stroke-linecap': 'round', 'stroke-linejoin': 'round' }));
const btn = (label, onclick, cls = '', attrs = {}) => h('button', { type: 'button', cls: 'btn ' + cls, onclick, ...attrs }, label);
const iconBtn = (name, label, onclick, cls = '') => h('button', { type: 'button', cls: 'ibtn ' + cls, 'aria-label': label, title: label, onclick }, icon(name));

// Thanh ô vuông kiểu thanh năng lượng trong game: mức nắm vững theo 10 ô.
function cells(value, label) {
  const n = Math.round(clamp(value, 0, 1) * 10);
  return h('span', { cls: 'cells', role: 'img', 'aria-label': label || `${Math.round(value * 100)} phần trăm` }, Array.from({ length: 10 }, (_, i) => h('i', { cls: i < n ? 'on' : '' })));
}
function toast(text) {
  const box = document.getElementById('toast');
  box.textContent = text; box.classList.add('show');
  clearTimeout(toast.t); toast.t = setTimeout(() => box.classList.remove('show'), 3200);
}
