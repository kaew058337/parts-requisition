const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const parts = [{ part: 'P-SHORT', name: 'ชื่อเดิม', unit: 'ชิ้น', type: 'LRU' }];
const kits = { '1': { kit: 'FLY AWAY KIT 1', total: 2, complete: 1, loans: [], extra: [], lastUse: '',
  items: [{ part: 'P-SHORT', name: 'SHORT ITEM', need: 3, have: 1, short: 2, locs: '', sns: '', reqs: [] }, { part: 'P-OK', name: 'OK ITEM', need: 1, have: 1, short: 0, locs: '', sns: '', reqs: [] }] } };
const open = async (page) => { await page.evaluate(() => window.__ktOpen()); await page.waitForTimeout(600); };
module.exports = [
  ['หน้า KIT: ปุ่มเบิกทดแทนขึ้นเฉพาะของที่ขาด', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_kits: kits, rpc_get_bootstrap: { parts } }); await open(page);
    t.eq(await page.locator('button[data-kr]').count(), 1); await ctx.close();
  }],
  ['กดเบิกทดแทน: เปิดฟอร์มเบิกและกรอก เครื่อง/ข้อขัดข้อง/P/N/ชื่อ/จำนวน/ประเภท ให้ครบ', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_kits: kits, rpc_get_bootstrap: { parts } }); await open(page);
    await page.evaluate(() => document.querySelector('button[data-kr]').click()); await page.waitForTimeout(500);
    const v = await page.evaluate(() => { const d = document.querySelector('#r-items .item'); return [document.getElementById('r-machine').value, document.getElementById('r-issue').value, d.querySelector('.f-part').value, d.querySelector('.f-name').value, d.querySelector('.f-qty').value, d.querySelector('.f-type').value, d.querySelector('.f-unit').value, document.getElementById('v-req').classList.contains('on')].join('|'); });
    t.eq(v, 'FLY AWAY KIT 1|ทดแทน FLY AWAY KIT|P-SHORT|SHORT ITEM|2|LRU|ชิ้น|true');
    t.eq(await page.locator('#r-items .item').count(), 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
