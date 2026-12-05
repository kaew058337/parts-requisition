const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const L = (seq, open, name) => ({ seq, open, late: 0, borrower: 'ช่าง', part: 'P' + seq, name, serial: '', purpose: '', qty: 1, out: '1/12/2569', due: '' });
module.exports = [
  ['ยืมอยู่: แสดงเฉพาะรายการที่ยังไม่ปิด', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: [], rpc_get_loans: [L(1, true, 'OPENITEM'), L(2, false, 'CLOSEDITEM')] });
    await page.waitForTimeout(1200);
    await page.evaluate(() => document.querySelector('#k-seg button[data-m=loan]').click()); await page.waitForTimeout(800);
    const tx = await page.innerText('#kl-list'); t.ok(tx.includes('OPENITEM')); t.ok(!tx.includes('CLOSEDITEM') && !tx.includes('ปิดแล้ว'), tx);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
