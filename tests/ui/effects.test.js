const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const soon = new Date(Date.now() + 45 * 864e5).toISOString().slice(0, 10);
const near = new Date(Date.now() + 10 * 864e5).toISOString().slice(0, 10);
const stock = [
  { part: 'CH4', name: 'NEAR', unit: 'L', qty: 1, lots: [{ seq: 4, serial: '', qty: 1, docNo: 'ยอดยกมา', type: 'SP', grp: 'สารเคมี', expire: 'n', expireIso: near }] },
  { part: 'CH1', name: 'OLD', unit: 'L', qty: 5, lots: [{ seq: 1, serial: '', qty: 5, docNo: 'ยอดยกมา', type: 'SP', grp: 'สารเคมี', expire: '1/1/2563', expireIso: '2020-01-01' }] },
  { part: 'CH2', name: 'SOON', unit: 'L', qty: 3, lots: [{ seq: 2, serial: '', qty: 3, docNo: 'ยอดยกมา', type: 'SP', grp: 'สารเคมี', expire: 'x', expireIso: soon }] },
  { part: 'CH3', name: 'FINE', unit: 'L', qty: 2, lots: [{ seq: 3, serial: '', qty: 2, docNo: 'ยอดยกมา', type: 'SP', grp: 'สารเคมี', expire: 'y', expireIso: '2099-01-01' }] }];
module.exports = [
  ['เอฟเฟกต์: การ์ดใกล้หมดอายุ/หมดอายุมีกรอบเตือน ส่วนที่ยังไม่ถึงไม่มี + ตัวเลขสรุปนับขึ้นแล้วจบที่ค่าจริง + ปุ่มมีคลื่น', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: stock });
    await page.waitForTimeout(1200);
    const c = await page.evaluate(() => [...document.querySelectorAll('#k-list .card')].map(e => e.innerText.includes('OLD') ? 'bad:' + e.classList.contains('exp-bad') : e.innerText.includes('SOON') ? 'soon:' + e.classList.contains('exp-soon') : e.innerText.includes('NEAR') ? 'near:' + e.classList.contains('exp-bad') : e.innerText.includes('FINE') ? 'fine:' + (e.classList.contains('exp-bad') || e.classList.contains('exp-soon')) : ''));
    t.eq(c.join(','), 'bad:true,near:true,soon:true,fine:false');
    const tx = await page.innerText('#k-list'); t.ok(/ใกล้หมดอายุ เหลือ \d+ วัน/.test(tx), JSON.stringify(tx.match(/ใกล้หมด[^\n]*/g))); t.ok(/หมดอายุแล้ว \(เกิน \d+ วัน\)/.test(tx)); t.eq((tx.match(/ใกล้หมดอายุ เหลือ/g)||[]).length, 1);
    t.ok((await page.innerText('#k-sum')).includes('4 Part number · 4 ล็อต · รวม 11 หน่วย'), await page.innerText('#k-sum'));
    await page.mouse.move(0, 0);
    const n = await page.evaluate(() => { const b = document.querySelector('#k-open'); const r = b.getBoundingClientRect(); b.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true, clientX: r.left + 5, clientY: r.top + 5 })); return b.querySelectorAll('.rip').length; });
    t.eq(n, 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
