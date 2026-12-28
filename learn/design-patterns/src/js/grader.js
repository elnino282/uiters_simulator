// Chấm câu trả lời tự luận theo rubric, chạy hoàn toàn trong trình duyệt. Bộ build dùng lại chính file này để chấm thử câu mẫu.
const Grader = (() => {
  const strip = s => String(s).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd');
  // Giữ dấu chấm, gạch dưới, ngoặc vuông của định danh; mọi thứ khác thành khoảng trắng.
  const tidy = s => ' ' + s.replace(/[`*“”"'’,;:!?()→]/g, ' ').replace(/\.(\s|$)/g, ' ').replace(/[-–—/]/g, ' ').replace(/\s+/g, ' ').trim() + ' ';
  const norm = s => tidy(strip(s));
  // Bản giữ dấu, cùng độ dài với bản bỏ dấu để so từng vị trí. “hoá” và “hóa” coi như một.
  const OLD = { 'oà': 'òa', 'oá': 'óa', 'oả': 'ỏa', 'oã': 'õa', 'oạ': 'ọa', 'oè': 'òe', 'oé': 'óe', 'oẻ': 'ỏe', 'oẽ': 'õe', 'oẹ': 'ọe', 'uỳ': 'ùy', 'uý': 'úy', 'uỷ': 'ủy', 'uỹ': 'ũy', 'uỵ': 'ụy' };
  const tone = s => tidy(String(s).normalize('NFC').toLowerCase()).replace(/(o[àáảãạèéẻẽẹ]|u[ỳýỷỹỵ])(?= )/g, m => OLD[m]);
  // Có gõ dấu thì phải khớp cả dấu, để “thừa” không khớp “thưa”. Gõ không dấu thì so không dấu.
  function read(answer) {
    const flat = norm(answer), toned = tone(answer), words = toned.trim().split(' ');
    const marked = words.filter(w => /[^\x00-\x7f¦¬]/.test(w)).length;
    return { flat, toned: toned.length === flat.length && marked / words.length > 0.15 ? toned : null };
  }
  const asText = t => typeof t === 'string' ? { flat: t, toned: null } : t;

  // Mọi vị trí của một cụm. Từ ngắn phải khớp trọn từ, tránh “gan” khớp “ngang”.
  function spots(t, phrase) {
    const p = norm(phrase).trim(), q = tone(phrase).trim(), out = [];
    if (!p) return out;
    for (let i = t.flat.indexOf(' ' + p); i >= 0; i = t.flat.indexOf(' ' + p, i + 1)) {
      const end = t.flat[i + 1 + p.length];
      if (!(end === ' ' || end === '.' || end === '_' || end === '[' || p.length > 6)) continue;
      if (t.toned && t.toned.slice(i + 1, i + 1 + q.length) !== q) continue;
      out.push(i);
    }
    return out;
  }
  function has(text, phrase) {
    const t = asText(text);
    if (spots(t, phrase).length) return true;
    // Định danh được khớp cả khi viết rời: “match sim” là MatchSim.
    const p = tone(phrase).trim(), tight = p.replace(/[\s_]/g, '');
    return /^[a-z]+(_[a-z]+)+$|^[a-z]{9,}$/.test(p) && t.flat.replace(/[\s_]/g, '').includes(tight);
  }
  const matches = (text, alt) => alt.split('+').every(part => has(text, part));

  // Một hiểu lầm bị phủ định (“không phải là Context kế thừa…”, “nhiều bạn nhầm là…”) thì không tính là sai.
  const LINK = '(?: (?:phải|là|thể|cần|nên|được|hề|còn|cho|nói|rằng|dám|nghĩ|có|nghĩa|gọi|coi|xem|nhận|bảo|đây|đó|nó|vẫn|hẳn|em|nhóm))*';
  const NOT = new RegExp(` (?:không|chưa|chẳng|chả|đừng|not|nhầm|lầm|tưởng)${LINK} $`), NOT_FLAT = new RegExp(strip(NOT.source).replace('lam|', '').replace('dung|', ''));
  function claims(t, alt) {
    if (!matches(t, alt)) return false;
    const at = spots(t, alt.split('+')[0]);
    return !at.length || at.some(i => !(t.toned ? NOT : NOT_FLAT).test((t.toned || t.flat).slice(Math.max(0, i - 60), i + 1)));
  }

  // Câu so sánh hai pattern: đủ từ khóa nhưng gắn nhầm tên là nói ngược. Chia câu trả lời theo tên pattern vừa nhắc, rồi đếm
  // đặc điểm đặt đúng bên và đặt nhầm bên. “A khác B ở chỗ…” vẫn đang nói về A, nên B ở đó không mở phần mới.
  const ASIDE = / (?:khac|giong|nhu|so|hon|khong phai|khong)(?: (?:voi|nhu|la|han|ca))* $/;
  // Tên đứng sau “không giống… là/thì” có thể hiểu hai cách, nên phần đó không tính cho ai.
  const UNSURE = / khong (?:giong|nhu)(?: (?:voi|nhu))? $/;
  function swapped(answer, sides) {
    const t = read(answer.replace(/[.;!?\n]+(?=\s|$)/g, ' ¦ ').replace(/,(?=\s)/g, ' ¬ ')), before = m => t.flat.slice(Math.max(0, m.at - 24), m.at + 1);
    const marks = sides.flatMap((s, side) => s.name.flatMap(n => spots(t, n).map(at => ({ at, side }))))
      .filter(m => (m.skip = UNSURE.test(before(m)) && / (?:la|thi) (?!o )/.test(t.flat.slice(m.at + 2, m.at + 34))) || !ASIDE.test(before(m))).sort((a, b) => a.at - b.at);
    // “…bên ngoài chọn là Strategy, còn…”: tên đứng cuối thì đặc điểm nằm phía trước.
    marks.forEach(m => { m.last = / (?:la|dung|chon|toi) $/.test(before(m)) && /^ [^ ]+(?: (?:method|pattern))?(?: (?:¦|¬|a|nha|do|con|nguoc lai|trong khi|va|nhung|neu|cai nao|ben nao|em|thua|da) | $)/.test(t.flat.slice(m.at)); });
    let own = 0, crossed = 0, from = 0;
    const count = (side, a, b) => {
      const part = { flat: t.flat.slice(a, b), toned: t.toned && t.toned.slice(a, b) };
      own += sides[side].says.filter(s => claims(part, s)).length; crossed += sides[1 - side].says.filter(s => claims(part, s)).length;
    };
    marks.forEach((m, i) => {
      const next = marks[i + 1];
      if (m.last) { count(m.side, from, m.at + 1); from = m.at; if (!next) return; }
      let end = next ? next.at + 1 : t.flat.length;
      if (next && next.last) { // Phần giữa thuộc về cả hai tên; chỉ chia được khi có từ nối.
        const cut = Math.max(...[' con ', ' nguoc lai ', ' trong khi ', ' ¦ '].map(w => t.flat.lastIndexOf(w, next.at)));
        if (cut <= m.at) { from = m.last ? m.at : next.at; return; }
        end = cut + 1; from = cut;
      } else from = end - 1;
      if (!m.skip && (!m.last || next?.last)) count(m.side, m.at, end);
    });
    return crossed > own;
  }

  function grade(item, answer) {
    const t = read(answer), words = t.flat.trim() ? t.flat.trim().split(' ').length : 0;
    const points = item.points.map(p => ({ ...p, hit: p.any.some(a => matches(t, a)) }));
    const wrong = (item.wrong || []).filter(w => w.any.some(a => claims(t, a)));
    if (item.sides && swapped(String(answer), item.sides)) { points.forEach(p => { p.hit = false; }); wrong.unshift({ fix: item.swap }); }
    let score = points.reduce((s, p) => s + (p.hit ? p.w : 0), 0) - wrong.length * 2;
    if (words < 8) score = Math.min(score, 4);
    return { score: Math.max(0, Math.min(10, score)), points, wrong, words, by: 'rubric' };
  }
  return { grade, norm, read, has, matches };
})();
if (typeof module !== 'undefined') module.exports = Grader;
