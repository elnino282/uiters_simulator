// Tô màu tối giản cho GDScript và Java: chú thích, chuỗi, từ khóa, tên kiểu, tên hàm, số.
const KEYWORDS = {
  gd: 'func var const class_name extends static signal enum if elif else for in while match return pass and or not is as null true false self super void await break continue preload',
  java: 'class interface abstract final public private protected static void int float double boolean return new if else for while switch case break this super extends implements null true false default throw String',
};
function highlight(code, lang) {
  const kw = new Set(KEYWORDS[lang].split(' '));
  const re = lang === 'gd'
    ? /(#[^\n]*)|(&?"(?:[^"\\\n]|\\.)*")|(\b\d[\w.]*\b)|([A-Za-z_]\w*)/g
    : /(\/\/[^\n]*|\/\*[\s\S]*?\*\/)|("(?:[^"\\\n]|\\.)*")|(\b\d[\w.]*\b)|([A-Za-z_]\w*)/g;
  let out = '', at = 0;
  for (const m of code.matchAll(re)) {
    out += esc(code.slice(at, m.index));
    const t = esc(m[0]);
    if (m[1]) out += `<span class="c">${t}</span>`;
    else if (m[2]) out += `<span class="s">${t}</span>`;
    else if (m[3]) out += `<span class="n">${t}</span>`;
    else if (kw.has(m[0])) out += `<span class="k">${t}</span>`;
    else if (/^[A-Z][a-z]/.test(m[0]) || /^[A-Z]{2,}[a-z]/.test(m[0])) out += `<span class="t">${t}</span>`;
    else if (code[m.index + m[0].length] === '(') out += `<span class="f">${t}</span>`;
    else out += t;
    at = m.index + m[0].length;
  }
  return out + esc(code.slice(at));
}
const langOf = code => /\b(func|extends \w+\n|var \w+\s*[:=]|match \w+:)|^\s*#/m.test(code) && !/;\s*(\/\/.*)?$/m.test(code) ? 'gd' : 'java';

// Khối code phác họa (không có số dòng).
function sketch(code, title) {
  return h('figure', { cls: 'code' }, title && h('figcaption', {}, title), h('pre', { tabindex: 0 }, h('code', { html: highlight(code, langOf(code)) })));
}
// Khối code thật trong repo: số dòng thật, đường dẫn mở đúng dòng trên GitHub, ghi chú theo dòng.
function source(sn, opts = {}) {
  const rows = highlight(sn.code, 'gd').split('\n');
  const notes = Object.fromEntries((opts.notes || []).map(n => [n.line, n.t]));
  const body = h('div', { cls: 'lines', tabindex: 0, role: 'group', 'aria-label': 'Code: ' + sn.title });
  rows.forEach((row, i) => {
    const line = sn.start + i;
    body.append(h('div', { cls: 'ln', 'data-line': line }, h('b', { 'aria-hidden': 'true' }, line), h('code', { html: row || ' ' })));
    if (notes[line]) body.append(h('div', { cls: 'lnote' }, span(notes[line])));
  });
  const fig = h('figure', { cls: 'code real' },
    h('figcaption', {}, h('span', {}, span(sn.title)), h('a', { href: permalink(sn), target: '_blank', rel: 'noopener', title: 'Mở trên GitHub' }, sn.file.replace(/^game\/scripts\//, '') + ':' + sn.start, icon('link', 14))),
    body);
  fig.mark = (a, b) => {
    let first = null;
    body.querySelectorAll('.ln').forEach(el => { const n = +el.dataset.line, on = n >= a && n <= b; el.classList.toggle('hot', on); if (on && !first) first = el; });
    if (first) body.scrollTo({ top: Math.max(0, first.offsetTop - body.offsetTop - 40), behavior: reduced() ? 'auto' : 'smooth' });
  };
  return fig;
}
const permalink = sn => `${DATA.repo}/blob/${DATA.commit}/${sn.file}#L${sn.start}-L${sn.end}`;
