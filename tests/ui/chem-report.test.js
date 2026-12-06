const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const G = (part, name, grp, qty, expire) => ({ part, name, unit: 'EA', qty, lots: [{ seq: Math.floor(Math.random() * 1e6), free: true, serial: '', qty, docNo: 'ยอดยกมา', type: 'SP', grp, location: 'X', expire, received: '', kit: '' }] });
module.exports = [
  ['รายงานสารเคมี: A4 แนวนอน ฟอนต์ 16 หัวเรื่อง/หัวตารางอยู่ใน thead เฉพาะสารเคมี', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: [G('PR1750', 'SEALANT', 'สารเคมี', 15, '01/03/2570'), G('A1', 'BOLT', '', 9, ''), G('PR1422', 'COMPOUND', 'สารเคมี', 11, '')] });
    await page.waitForTimeout(1200);
    await page.evaluate(() => { window.print = function () {}; });
    await page.evaluate(() => { document.getElementById('ex-btn').click(); const k = document.getElementById('ex-kind'); k.value = 'chem'; k.dispatchEvent(new Event('change')); document.getElementById('ex-pdf').click(); });
    await page.waitForTimeout(900);
    const h = await page.evaluate(() => document.getElementById('print-area').innerHTML);
    t.ok(h.includes('rp16') && h.includes('<thead>'), h);
    t.ok(/<thead>[\s\S]*รายงานพัสดุสารเคมีคงเหลือ[\s\S]*ลำดับ[\s\S]*P\/N[\s\S]*ชื่อพัสดุ[\s\S]*จำนวน[\s\S]*หน่วยนับ[\s\S]*วันหมดอายุ[\s\S]*<\/thead>/.test(h));
    t.ok(h.includes('PR1750') && h.includes('PR1422') && !h.includes('BOLT'));
    t.ok(await page.evaluate(() => document.getElementById('pg').textContent.includes('A4 landscape')));
    const fs = await page.evaluate(() => { const d = document.querySelector('#print-area .rp'); return d ? getComputedStyle(d).fontSize : ''; });
    t.ok(fs, 'font size');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
