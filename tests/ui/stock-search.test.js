const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const stock = [{ part: 'IN1', name: 'IN STOCK ITEM', unit: 'EA', qty: 1, lots: [{ seq: 1, serial: '', qty: 1, docNo: 'ยอดยกมา', type: 'SP', location: 'A1', received: '1/1/2569' }] }];
const known = (q) => ({ q, total: 2, results: [
  { part: 'OUT1', name: 'OUT ITEM WITH PHOTO', lastRecv: '1/11/2569', lastIssue: '2/11/2569', lastIssueTo: 'ช่าง', pending: [], serialsOut: [] },
  { part: 'OUT2', name: 'OUT ITEM NO PHOTO', lastRecv: '', lastIssue: '', pending: [], serialsOut: [] }] });
const mocks = { rpc_get_stock: stock, rpc_search_parts: (b) => known(b.p.q), rpc_get_part_photos: { OUT1: { p: 'k1', t: 1, more: [] } } };
module.exports = [
  ['ค้นพัสดุที่หมดคลังแล้ว: การ์ด "ไม่มีของคงคลัง" แสดงรูปประกอบ (มีรูปขึ้นรูป ไม่มีรูปขึ้นปุ่มเพิ่มรูป)', async (b) => {
    const { page, ctx, errors } = await openApp(b, mocks);
    await goView(page, 'stk'); await page.waitForTimeout(500);
    await page.fill('#k-search', 'OUT'); await page.waitForTimeout(1200);
    t.eq(await page.locator('#k-list img[data-pz="OUT1"]').count(), 1, 'ต้องมีรูปของ OUT1');
    t.eq(await page.locator('#k-list button[data-pa="OUT2"]').count(), 1, 'OUT2 ไม่มีรูป ต้องมีปุ่มเพิ่มรูป');
    t.eq((await page.locator('#k-list').innerText()).includes('ไม่มีของคงคลัง'), true);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
