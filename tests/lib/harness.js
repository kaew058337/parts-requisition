// ตัวช่วยทดสอบหน้าจอ: เสิร์ฟ pages/ จากดิสก์ + จำลอง RPC ของ Supabase (ไม่แตะข้อมูลจริง ไม่ใช้อินเทอร์เน็ต)
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..', '..', 'pages');
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' };
const BOOT = { today: '2026-12-01', parts: [], users: [], techs: [], receivers: [], loansOverdue: 0 };

async function launch() { return chromium.launch(); }

// mocks: { rpc_name: value | (body)=>value }  — ตัวที่ไม่ระบุตอบ []
async function openApp(browser, mocks = {}, opts = {}) {
  const ctx = await browser.newContext({ viewport: opts.viewport || { width: 430, height: 900 }, serviceWorkers: 'block' });
  const page = await ctx.newPage();
  const errors = [], calls = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.route('**/rest/v1/rpc/**', r => {
    const name = r.request().url().split('/rpc/')[1].split('?')[0];
    let body = {}; try { body = JSON.parse(r.request().postData() || '{}'); } catch (e) {}
    calls.push({ name, body });
    let v = name in mocks ? mocks[name] : (name === 'rpc_get_bootstrap' ? BOOT : []);
    if (typeof v === 'function') v = v(body);
    if (name === 'rpc_get_bootstrap' && mocks[name] && typeof mocks[name] === 'object') v = Object.assign({}, BOOT, mocks[name]);
    r.fulfill({ status: 200, contentType: 'application/json', headers: CORS, body: JSON.stringify(v) });
  });
  await page.route('https://app.test/**', r => {
    const u = new URL(r.request().url()).pathname;
    const f = path.join(ROOT, u === '/' ? 'index.html' : u);
    if (fs.existsSync(f) && fs.statSync(f).isFile())
      r.fulfill({ status: 200, contentType: f.endsWith('.js') ? 'application/javascript' : 'text/html', headers: CORS, body: fs.readFileSync(f) });
    else r.fulfill({ status: 404, body: '' });
  });
  await page.route(/^https?:\/\/(?!app\.test|.*supabase)/, r => r.abort());   // ภายนอก (ฟอนต์/CDN) ไม่ต้องโหลด
  await page.addInitScript(n => { try { localStorage.setItem('op-name', n); } catch (e) {} }, opts.user || 'ทดสอบ');
  await page.goto('https://app.test/');
  await page.waitForFunction(() => document.querySelector('#r-items .item'), null, { timeout: 15000 });
  await page.waitForTimeout(400);
  return { page, ctx, errors, calls };
}
const goView = (page, v) => page.evaluate(v => document.querySelector('[data-v=' + v + ']').click(), v);

module.exports = { launch, openApp, goView };
