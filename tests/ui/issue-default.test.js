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
  ['จ่ายยอดยกมา: มีใบเบิกค้างรับของ P/N เดียวกัน → ค่าเริ่มต้นเป็น "จ่ายตรง" ไม่ใช่ใบเบิก', async (b) => {
    const pend = [{ row: 5, docNo: '015081269', part: 'SP1', name: 'BOLT', remain: 4, machine: 'T1', qty: 4, unit: 'EA' }];
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: stock, rpc_get_pending_receive: pend });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('#k-list button[data-is]').click()); await page.waitForTimeout(800);
    t.eq(await page.inputValue('#fi-doc'), '-1');
    t.eq(await page.$$eval('#fi-doc option', e => e.length), 2);
    await page.selectOption('#fi-doc', '0'); await page.waitForTimeout(200);
    t.eq(await page.inputValue('#fi-tail'), 'T1');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
