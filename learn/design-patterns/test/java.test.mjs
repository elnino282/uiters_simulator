// Biên dịch và chạy thật mọi đoạn Java của phần dành cho người mới, rồi so kết quả in ra với lời dẫn từng bước.
//   node --test test/java.test.mjs            JAVA_BIN=<thư mục chứa java, javac> nếu máy không có sẵn trên PATH
//   ONLY=strategy node --test …               chỉ một bài
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

const EASY = path.resolve(import.meta.dirname, '../content/easy');
const bin = [process.env.JAVA_BIN, '/opt/homebrew/opt/openjdk@17/bin', ''].filter(x => x !== undefined).find(d => spawnSync(path.join(d, 'javac'), ['-version']).status === 0);

const samples = [];
for (const f of fs.readdirSync(EASY).filter(f => f !== 'terms.mjs')) {
  const id = f.replace('.mjs', ''); if (process.env.ONLY && process.env.ONLY !== id) continue;
  const d = (await import(path.join(EASY, f))).default;
  if (id === 'base') d.forEach((b, i) => b.walk && samples.push([`nền tảng ${i + 1}`, b.walk])); else samples.push([`${id}: trước`, d.before], [`${id}: sau`, d.after]);
}
for (const [name, w] of samples) test(name, { skip: bin === undefined && 'máy không có JDK' }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'dp-java-'));
  try {
    const src = 'import java.util.*;\n' + w.code.replace(/^import .*$/gm, '').replace('class Main', 'public class Main');
    fs.writeFileSync(path.join(dir, 'Main.java'), src);
    const c = spawnSync(path.join(bin, 'javac'), ['-encoding', 'UTF-8', 'Main.java'], { cwd: dir, encoding: 'utf8' }); assert.equal(c.status, 0, c.stderr);
    const r = spawnSync(path.join(bin, 'java'), ['-Dfile.encoding=UTF-8', '-Dstdout.encoding=UTF-8', '-cp', dir, 'Main'], { encoding: 'utf8' }); assert.equal(r.status, 0, r.stderr);
    assert.deepEqual(r.stdout.trimEnd().split('\n'), w.run.flatMap(s => s.out ? [].concat(s.out) : []));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});
