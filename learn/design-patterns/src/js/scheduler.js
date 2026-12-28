// Lịch ôn và mức nắm vững. Thuần tính toán, không chạm DOM, để kiểm thử được bằng Node.
const Scheduler = (() => {
  // Khoảng ôn giãn dần (phút), thu gọn cho một buổi học 6 giờ.
  const STEPS = [2, 8, 25, 60, 150];
  const PASS = 0.7;

  // grade: 0..1. Sai thì về nấc đầu và vào hàng đợi; đúng thì lên một nấc; đúng ngay lần đầu thì nhảy tới nấc 25 phút.
  function answer(item, grade, now) {
    const it = { box: -1, seen: 0, lapses: 0, ...item };
    if (grade < 0.5) { it.box = 0; it.lapses++; }
    else if (grade < PASS) it.box = Math.max(0, Math.min(it.box, 1));
    else it.box = it.seen ? it.box + 1 : 2;
    it.seen++; it.last = grade; it.at = now;
    it.due = it.box >= STEPS.length ? null : now + STEPS[Math.max(0, it.box)] * 60000;
    return it;
  }
  const isDue = (it, now) => !!it && it.due != null && it.due <= now;

  // Câu đến hạn: yếu trước, rồi xen kẽ pattern để hai câu liền nhau không cùng một pattern (interleaving).
  function queue(items, now, patternOf, limit = Infinity, ahead = false) {
    const due = Object.entries(items).filter(([, it]) => ahead ? it.due != null : isDue(it, now))
      .sort((a, b) => a[1].last - b[1].last || a[1].due - b[1].due).map(([id]) => id);
    const out = [];
    let prev = null;
    while (due.length && out.length < limit) {
      let i = due.findIndex(id => patternOf(id) !== prev);
      if (i < 0) i = 0;
      const [id] = due.splice(i, 1);
      out.push(id); prev = patternOf(id);
    }
    return out;
  }
  const nextDue = items => Object.values(items).reduce((m, it) => it.due != null && (m == null || it.due < m) ? it.due : m, null);

  // Nắm vững = thẻ 20%, trắc nghiệm 30%, vấn đáp 50%. Câu cốt lõi nặng gấp đôi; câu chưa làm tính 0.
  function mastery(d, items) {
    const mean = list => {
      let sum = 0, w = 0;
      for (const x of list) { const k = x.core ? 2 : 1; w += k; sum += k * (items[x.id]?.last || 0); }
      return w ? sum / w : 0;
    };
    const cards = mean(d.cards), quiz = mean(d.quiz), viva = mean(d.viva);
    return { cards, quiz, viva, all: 0.2 * cards + 0.3 * quiz + 0.5 * viva };
  }
  const label = m => m === 0 ? 'chưa luyện' : m < 0.45 ? 'còn yếu' : m < 0.75 ? 'tạm ổn' : 'vững';

  return { STEPS, PASS, answer, isDue, queue, nextDue, mastery, label };
})();
if (typeof module !== 'undefined') module.exports = Scheduler;
