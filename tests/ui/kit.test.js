const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const parts = [{ part: 'P-SHORT', name: 'ชื่อเดิม', unit: 'ชิ้น', type: 'LRU' }];
const kits = { '1': { kit: 'FLY AWAY KIT 1', total: 2, complete: 1, loans: [], extra: [], lastUse: '',
  items: [{ part: 'P-SHORT', name: 'SHORT ITEM', need: 3, have: 1, short: 2, locs: '', sns: '', reqs: [] }, { part: 'P-OK', name: 'OK ITEM', need: 1, have: 1, short: 0, locs: '', sns: '', reqs: [] }] } };
const withReq = JSON.parse(JSON.stringify(kits)); withReq['1'].items.push({ part: 'P-HAS', name: 'HAS REQ', need: 1, have: 0, short: 1, locs: '', sns: '', reqs: [{ doc: '123456789', date: '1/12/2569', remain: 1 }] });
const open = async (page) => { await page.evaluate(() => window.__ktOpen()); await page.waitForTimeout(600); };
module.exports = [
  ['หน้า KIT: ปุ่มซ่อนอยู่ แตะที่พัสดุที่ขาดแล้วปุ่มเบิกทดแทนจึงขึ้น (แตะอีกครั้งซ่อน)', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_kits: kits, rpc_get_bootstrap: { parts } }); await open(page);
    const vis = () => page.locator('button[data-kr]').first().isVisible();
    t.eq(await vis(), false);
    await page.locator('.ci[data-kc]').first().click({ position: { x: 20, y: 10 } }); t.eq(await vis(), true);
    await page.locator('.ci[data-kc]').first().click({ position: { x: 20, y: 10 } }); t.eq(await vis(), false);
    await ctx.close();
  }],
  ['พัสดุที่มีใบเบิกทดแทนแล้ว ไม่มีปุ่มและไม่ตอบสนองการแตะ / ของที่ครบไม่มีปุ่ม', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_kits: withReq, rpc_get_bootstrap: { parts } }); await open(page);
    t.eq(await page.locator('button[data-kr]').count(), 1);          // เฉพาะ P-SHORT
    t.eq(await page.locator('.ci[data-kc]').count(), 1);
    await ctx.close();
  }],
  ['กดเบิกทดแทน: เปิดฟอร์มเบิกและกรอก เครื่อง/ข้อขัดข้อง/P/N/ชื่อ/จำนวน/ประเภท ให้ครบ', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_kits: kits, rpc_get_bootstrap: { parts } }); await open(page);
    await page.locator('.ci[data-kc]').first().click({ position: { x: 20, y: 10 } }); await page.locator('button[data-kr]').first().click(); await page.waitForTimeout(500);
    const v = await page.evaluate(() => { const d = document.querySelector('#r-items .item'); return [document.getElementById('r-machine').value, document.getElementById('r-issue').value, d.querySelector('.f-part').value, d.querySelector('.f-name').value, d.querySelector('.f-qty').value, d.querySelector('.f-type').value, d.querySelector('.f-unit').value, document.getElementById('v-req').classList.contains('on')].join('|'); });
    t.eq(v, 'FLY AWAY KIT 1|ทดแทน FLY AWAY KIT|P-SHORT|SHORT ITEM|2|LRU|ชิ้น|true');
    t.eq(await page.locator('#r-items .item').count(), 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
