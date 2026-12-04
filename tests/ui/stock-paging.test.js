const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const stock = Array.from({ length: 130 }, (_, i) => ({ part: 'P' + String(i).padStart(3, '0'), name: 'ITEM ' + i, unit: 'EA', qty: 1, lots: [{ seq: i + 1, serial: '', qty: 1, docNo: 'ยอดยกมา', type: 'SP', location: 'A1' }] }));
module.exports = [
  ['คลังบนมือถือ: วาดการ์ดทีละ 40 แล้วเลื่อนลงโหลดเพิ่มจนครบ 130 ; ค้นหาแล้วเริ่มใหม่', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: stock });
    await goView(page, 'stk'); await page.waitForTimeout(700);
    t.eq(await page.locator('#k-list > .card').count(), 40);
    for (let i = 0; i < 6; i++) { await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight)); await page.waitForTimeout(400); }
    t.eq(await page.locator('#k-list > .card').count(), 130); t.eq(await page.locator('#k-more').count(), 0);
    await page.fill('#k-search', 'ITEM 12'); await page.waitForTimeout(700);
    t.ok(await page.locator('#k-list > .card').count() < 40, 'ค้นหาแล้วต้องเหลือไม่เกิน 40');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['คลังบนมือถือ: กดปุ่ม แสดงเพิ่ม ได้ (สำรองกรณีไม่เลื่อน)', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_stock: stock });
    await goView(page, 'stk'); await page.waitForTimeout(700);
    await page.evaluate(() => { document.getElementById('k-more-b').click(); }); await page.waitForTimeout(300);
    t.ok(await page.locator('#k-list > .card').count() >= 80); await ctx.close();
  }],
];
