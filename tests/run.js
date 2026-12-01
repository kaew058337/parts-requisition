#!/usr/bin/env node
// รันทั้งหมด:  node tests/run.js        (ต้องมี playwright + chromium)
// ขั้นตอน: 1) pages/index.html ตรงกับ Index.html  2) syntax ของสคริปต์  3) ทดสอบหน้าจอ
const fs = require('fs'), path = require('path'), cp = require('child_process');
const ROOT = path.join(__dirname, '..');
let fail = 0, pass = 0;
const ok = (n) => { pass++; console.log('  ✓', n); };
const bad = (n, e) => { fail++; console.log('  ✗', n, '\n     ', String(e && e.message || e).split('\n')[0]); };

(async () => {
  console.log('1) โครงสร้าง');
  try {                                   // pages/index.html ต้องเป็นผลของ build จาก Index.html ล่าสุด
    const before = fs.readFileSync(path.join(ROOT, 'pages/index.html'), 'utf8');
    cp.execFileSync('python3', ['scripts/build_pages.py'], { cwd: ROOT, stdio: 'pipe' });
    const after = fs.readFileSync(path.join(ROOT, 'pages/index.html'), 'utf8');
    if (before !== after) { bad('pages/index.html ตรงกับ Index.html', 'ไม่ตรง — ลืมรัน build_pages.py (ไฟล์ถูก build ให้ใหม่แล้ว)'); } else ok('pages/index.html ตรงกับ Index.html');
  } catch (e) { bad('build_pages.py', e); }
  try {
    const html = fs.readFileSync(path.join(ROOT, 'pages/index.html'), 'utf8');
    const js = [...html.matchAll(/<script(?![^>]*src)[^>]*>([\s\S]*?)<\/script>/g)].map(m => m[1]).join('\n;\n');
    const tmp = path.join(require('os').tmpdir(), 'pr-all.js'); fs.writeFileSync(tmp, js);
    cp.execFileSync('node', ['--check', tmp], { stdio: 'pipe' }); ok('syntax ของสคริปต์ในหน้าเว็บ');
  } catch (e) { bad('syntax ของสคริปต์ในหน้าเว็บ', e.stderr || e); }
  try {
    const sw = fs.readFileSync(path.join(ROOT, 'pages/sw.js'), 'utf8');
    if (!/const V = 'v\d+'/.test(sw)) throw new Error("ไม่พบ const V = 'vNN' ใน sw.js"); ok('sw.js มีเลขเวอร์ชัน');
  } catch (e) { bad('sw.js', e); }

  console.log('2) หน้าจอ (Playwright, จำลอง RPC)');
  const { launch } = require('./lib/harness');
  const only = process.argv[2];
  const files = fs.readdirSync(path.join(__dirname, 'ui')).filter(f => f.endsWith('.test.js') && (!only || f.includes(only)));
  let browser;
  try { browser = await launch(); } catch (e) { bad('เปิด Chromium', e); }
  if (browser) {
    for (const f of files) {
      console.log(' ', f);
      for (const [name, fn] of require('./ui/' + f)) {
        try { await fn(browser); ok(name); } catch (e) { bad(name, e); }
      }
    }
    await browser.close();
  }
  console.log(`\nผ่าน ${pass} · ไม่ผ่าน ${fail}`);
  process.exit(fail ? 1 : 0);
})();
