const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const parts = [{ part: 'AAA1', name: 'PART A', unit: 'EA', type: 'LRU' }, { part: 'BBB2', name: 'PART B', unit: 'EA', type: 'SP' }, { part: 'CCC3', name: 'PART C', unit: 'EA', type: '' }];
const val = (page) => page.evaluate(() => { const d = document.querySelector('#r-items .item'); return { type: d.querySelector('.f-type').value, hint: d.querySelector('.f-ty-hint').style.display }; });
module.exports = [
  ['กรอก P/N ที่รู้จัก -> เติมประเภทให้อัตโนมัติ (LRU/SP)', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_bootstrap: { parts } });
    await goView(page, 'req');
    await page.fill('#r-items .f-part', 'AAA1'); t.eq((await val(page)).type, 'LRU');
    await page.fill('#r-items .f-part', 'BBB2'); t.eq((await val(page)).type, 'SP');
    await ctx.close();
  }],
  ['P/N ที่ไม่เคยเบิก -> ไม่เติมประเภท', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_bootstrap: { parts } });
    await goView(page, 'req');
    await page.fill('#r-items .f-part', 'CCC3'); t.eq((await val(page)).type, '');
    await ctx.close();
  }],
  ['ผู้ใช้เลือกประเภทเองแล้ว -> ระบบไม่ทับ', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_bootstrap: { parts } });
    await goView(page, 'req');
    await page.selectOption('#r-items .f-type', 'LRU');
    await page.fill('#r-items .f-part', 'BBB2'); t.eq((await val(page)).type, 'LRU');
    await ctx.close();
  }],
  ['เลือก TCI ไว้ก่อน -> คง TCI เปลี่ยนแค่ LRU/SP', async (b) => {
    const { page, ctx } = await openApp(b, { rpc_get_bootstrap: { parts } });
    await goView(page, 'req');
    await page.fill('#r-items .f-part', 'AAA1');
    await page.evaluate(() => { const s = document.querySelector('#r-items .f-type'); s.value = 'SP(TCI)'; });
    await page.fill('#r-items .f-part', 'AAA1'); await page.fill('#r-items .f-part', 'BBB2');
    t.eq((await val(page)).type, 'SP(TCI)');
    await ctx.close();
  }],
];
