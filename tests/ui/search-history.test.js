const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const G = (part, name) => ({ part, name, unit: 'EA', qty: 3, lots: [{ seq: Math.floor(Math.random() * 1e6), free: true, serial: '', qty: 3, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: 'X', expire: '', received: '', kit: '' }] });
module.exports = [
  ['ประวัติค้นหา: เก็บ 5 ล่าสุด แสดงตอนช่องว่าง แตะแล้วค้นซ้ำ ล้างได้', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_stock: [G('AAA1', 'ONE'), G('BBB2', 'TWO')] });
    await page.waitForTimeout(1200);
    await page.evaluate(() => document.querySelector('[data-v=stk]') && document.querySelector('[data-v=stk]').click()); await page.waitForTimeout(500);
    for (const w of ['aaa1', 'bbb2', 'ccc3', 'ddd4', 'eee5', 'fff6']) { await page.fill('#k-search', w); await page.press('#k-search', 'Enter'); await page.fill('#k-search', ''); await page.waitForTimeout(80); }
    await page.focus('#k-search'); await page.waitForTimeout(200);
    const items = await page.$$eval('#sh-box .sh-i', e => e.map(x => x.textContent.trim()));
    t.eq(items.join(','), 'fff6,eee5,ddd4,ccc3,bbb2');
    await page.click('#sh-box .sh-i:nth-child(6)'); await page.waitForTimeout(400);
    t.eq(await page.inputValue('#k-search'), 'bbb2'); t.ok((await page.innerText('#k-list')).includes('BBB2'));
    t.eq(await page.evaluate(() => document.getElementById('sh-box').style.display), 'none');
    await page.fill('#k-search', ''); await page.focus('#k-search'); await page.waitForTimeout(150);
    await page.click('#sh-box [data-clr]'); await page.waitForTimeout(100);
    t.eq(await page.evaluate(() => localStorage.getItem('sh:k-search')), null);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
