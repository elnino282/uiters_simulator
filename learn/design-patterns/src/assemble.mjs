// Ghép nội dung, ảnh, CSS và script thành một file HTML duy nhất, mở được bằng cách bấm đúp.
import fs from 'node:fs';
import path from 'node:path';

const SCRIPTS = ['js/util.js', 'js/scheduler.js', 'js/grader.js', 'js/store.js', 'js/highlight.js', 'js/uml.js', 'js/seq.js', 'js/practice.js',
  'sims/_frame.js', 'sims/strategy.js', 'sims/template-method.js', 'sims/state.js', 'sims/observer.js', 'sims/mediator.js', 'sims/facade.js', 'sims/command.js', 'sims/memento.js', 'sims/builder.js',
  'js/learn.js', 'js/easy.js', 'js/pages.js', 'js/app.js'];

export async function assemble({ HERE, COMMIT, patterns, general }) {
  const src = f => fs.readFileSync(path.join(HERE, 'src', f), 'utf8');
  const images = {};
  for (const d of patterns) {
    if (d.stage2.image) images[d.stage2.image.file] = 'data:image/webp;base64,' + fs.readFileSync(path.join(HERE, 'assets', d.stage2.image.file)).toString('base64');
    // Chỉ dùng khi kiểm tra, không cần gửi xuống trình duyệt.
    for (const s of Object.values(d.snippets)) delete s.has;
    for (const c of [...d.stage1.cite, ...d.stage2.cite]) delete c.key;
    for (const w of d.stage2.walk) for (const n of w.notes || []) delete n.has;
    delete d.allow;
  }
  const data = { repo: 'https://github.com/elnino282/uiters_simulator', commit: COMMIT, reportCommit: '4c559c3f', patterns, general, images };
  const js = SCRIPTS.map(f => `// --- ${f}\n${src(f)}`).join('\n');
  if (js.includes('</script')) throw new Error('script chứa </script');
  const html = src('index.html')
    .replace('/*CSS*/', () => src('styles.css'))
    .replace('/*DATA*/', () => JSON.stringify(data).replace(/</g, '\\u003c'))
    .replace('/*JS*/', () => js);
  fs.mkdirSync(path.join(HERE, 'dist'), { recursive: true });
  fs.writeFileSync(path.join(HERE, 'dist/index.html'), html);
  console.log(`dist/index.html: ${(html.length / 1024).toFixed(0)} KB, ${patterns.length} pattern, code tại ${COMMIT.slice(0, 8)}`);
}
