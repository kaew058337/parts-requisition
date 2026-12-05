const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const stock = [
  { part: 'CH1', name: 'THINNER', unit: 'L', qty: 5, lots: [{ seq: 7, free: true, serial: '', qty: 5, docNo: 'ยอดยกมา', type: 'SP', grp: 'สารเคมี', location: 'C1', expire: '1/1/2570', expireIso: '2027-01-01' }] },
  { part: 'SP1', name: 'BOLT', unit: 'EA', qty: 9, lots: [{ seq: 8, free: true, serial: '', qty: 9, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: 'A1' }] },
  { part: 'SP2', name: 'NUT', unit: 'EA', qty: 4, lots: [{ seq: 9, free: false, serial: '', qty: 4, docNo: 'R1', type: 'SP', grp: '', location: 'A2' }] }];
const mocks = { rpc_get_stock: stock, rpc_issue_from_lot: { ok: true, direct: true } };
const prep = async (page) => { await page.evaluate(() => { try { localStorage.setItem('op-name', 'ทดสอบ'); } catch (e) {} }); };
module.exports = [
  ['เมนูสารเคมี: แสดงเฉพาะสารเคมี กด จ่าย → จ่ายตรง (ไม่มีใบเบิก) ตามจำนวน', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, mocks); await prep(page);
    await page.evaluate(() => document.querySelector('nav button[data-v=chm]').click()); await page.waitForTimeout(600);
    const txt = await page.innerText('#k-list'); t.ok(txt.includes('THINNER')); t.ok(!txt.includes('BOLT'), 'ต้องไม่แสดงพัสดุทั่วไป');
    await page.evaluate(() => document.querySelector('#k-list button[data-is]').click());
    await page.fill('#cq-qty', '2'); await page.fill('#cq-tech', 'ส.อ.ทดสอบ');
    await page.evaluate(() => document.getElementById('cq-submit').click()); await page.waitForTimeout(700);
    const c = calls.filter(x => x.name === 'rpc_issue_from_lot'); t.eq(c.length, 1);
    t.eq(c[0].body.p.lotSeq, 7); t.eq(String(c[0].body.p.qty), '2'); t.eq(c[0].body.p.docNo, ''); t.eq(c[0].body.p.tail, 'ALL SAAB'); t.eq(c[0].body.p.tech, 'ส.อ.ทดสอบ');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['จ่ายเกินคงเหลือ: ไม่ส่งไปฐานข้อมูล', async (b) => {
    const { page, ctx, calls } = await openApp(b, mocks); await prep(page);
    await page.evaluate(() => document.querySelector('nav button[data-v=chm]').click()); await page.waitForTimeout(600);
    await page.evaluate(() => document.querySelector('#k-list button[data-is]').click());
    await page.fill('#cq-qty', '6'); await page.fill('#cq-tech', 'x');
    await page.evaluate(() => document.getElementById('cq-submit').click()); await page.waitForTimeout(400);
    t.eq(calls.filter(x => x.name === 'rpc_issue_from_lot').length, 0); await ctx.close();
  }],
  ['ปุ่มสแกนที่หัวแอป: พัสดุทั่วไป → จ่ายเร็ว (เครื่องว่าง) ; สารเคมี → จ่ายเร็ว (ALL SAAB) ; เปลี่ยนเครื่องแล้วส่งค่าไปด้วย', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, mocks); await prep(page);
    await page.evaluate(() => {
      window.__code = 'https://app.test/?l=8';
      window.BarcodeDetector = class { detect() { return Promise.resolve([{ rawValue: window.__code }]); } };
      const cv = document.createElement('canvas'); cv.width = 320; cv.height = 240; const g = cv.getContext('2d'); let n = 0; setInterval(() => { g.fillStyle = n++ % 2 ? '#222' : '#ddd'; g.fillRect(0, 0, 320, 240); }, 50); document.body.appendChild(cv); cv.style.display = 'none';
      navigator.mediaDevices.getUserMedia = () => Promise.resolve(cv.captureStream(10));
    });
    await page.evaluate(() => document.getElementById('scan-btn').click()); await page.waitForTimeout(1800);
    t.eq(await page.locator('#cq-bg.on').count(), 1, 'BOLT ต้องเปิดจ่ายเร็ว');
    t.eq(await page.inputValue('#cq-tail'), '', 'พัสดุทั่วไปไม่ระบุเครื่อง');
    t.ok((await page.innerText('#cq-title')).includes('จ่ายด่วน'));
    await page.evaluate(() => document.getElementById('cq-x').click());
    await page.evaluate(() => { window.__code = 'https://app.test/?l=7'; }); await page.waitForTimeout(2500);
    t.eq(await page.locator('#cq-bg.on').count(), 1, 'THINNER ต้องเปิดจ่ายเร็ว');
    t.ok((await page.innerText('#cq-info')).includes('THINNER'));
    t.eq(await page.inputValue('#cq-tail'), 'ALL SAAB');
    await page.selectOption('#cq-tail', '70203'); await page.fill('#cq-tech', 'ช่าง');
    await page.evaluate(() => document.getElementById('cq-submit').click()); await page.waitForTimeout(700);
    t.eq(calls.filter(x => x.name === 'rpc_issue_from_lot')[0].body.p.tail, '70203');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['สแกนด้วย jsqr.js (เครื่องที่ไม่มี BarcodeDetector เช่น iPhone): อ่าน QR จริงที่ระบบสร้างเอง แล้วเปิดจ่ายเร็ว', async (b) => {
    const fs = require('fs'), path = require('path');
    const src = fs.readFileSync(path.join(__dirname, '..', '..', 'Index.html'), 'utf8');
    const a = src.indexOf('var QR=(function(){'), z = src.indexOf('})();', a) + 5; const qrSrc = src.slice(a, z);
    const { page, ctx, errors } = await openApp(b, mocks); await prep(page);
    await page.evaluate((qrSrc) => {
      delete window.BarcodeDetector;
      const QRX = (new Function(qrSrc + '; return QR;'))();
      const svg = QRX.svg('https://app.test/?l=7', 'M', 1);
      const img = new Image(); const cv = document.createElement('canvas'); cv.width = 480; cv.height = 480; document.body.appendChild(cv); cv.style.display = 'none';
      const g = cv.getContext('2d'); let ok = false;
      img.onload = () => { ok = true; }; img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg.replace('<svg', '<svg width="400" height="400"'));
      setInterval(() => { g.fillStyle = '#fff'; g.fillRect(0, 0, 480, 480); if (ok) g.drawImage(img, 40, 40, 400, 400); }, 60);
      navigator.mediaDevices.getUserMedia = () => Promise.resolve(cv.captureStream(15));
    }, qrSrc);
    await page.evaluate(() => document.getElementById('scan-btn').click()); await page.waitForTimeout(4000);
    t.eq(await page.locator('#cq-bg.on').count(), 1, 'jsQR ต้องอ่าน QR แล้วเปิดจ่ายเร็ว: ' + await page.innerText('#cs-msg'));
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['สแกนด้วยกล้องมือถือปกติ (ลิงก์ ?l=): ยอดยกมา/คืนคลัง → จ่ายเร็ว ; ล็อตตามใบเบิก → การ์ดเต็ม', async (b) => {
    const { page, ctx, errors } = await openApp(b, mocks); await prep(page);
    await page.goto('https://app.test/?l=7'); await page.waitForTimeout(3500);
    t.eq(await page.locator('#cq-bg.on').count(), 1); t.eq(await page.locator('#sl-bg.on').count(), 0);
    await page.goto('https://app.test/?l=9'); await page.waitForTimeout(3500);
    t.eq(await page.locator('#cq-bg.on').count(), 0); t.eq(await page.locator('#sl-bg.on').count(), 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
