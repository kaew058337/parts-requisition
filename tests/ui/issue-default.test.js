const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const stock = [{ part: 'SP1', name: 'BOLT', unit: 'EA', qty: 9, lots: [{ seq: 8, free: true, serial: '', qty: 9, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: 'A1' }] }];
module.exports = [
  ['หน้าคลัง กดจ่าย: จำนวนที่จ่ายเริ่มต้น 1 (ไม่ใช่ทั้งล็อต)', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: stock, rpc_get_pending_receive: [] });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('#k-list button[data-is]').click()); await page.waitForTimeout(800);
    t.eq(await page.inputValue('#fi-qty'), '1');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
