const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const stock = [{ part: 'P1', name: 'ITEM', unit: 'EA', qty: 1, lots: [{ seq: 7, serial: '', qty: 1, docNo: 'ยอดยกมา', type: 'SP', location: 'A1', received: '1/1/2569', expire: '16/4/2570', expireIso: '2027-04-16' }] }];
const mocks = { rpc_get_stock: stock, rpc_edit_lot: { ok: true, changes: ['วันหมดอายุ'] } };
module.exports = [
  ['แก้ไขล็อต: ช่องวันหมดอายุเติมค่าเดิม และส่งค่าใหม่/ค่าว่างไป rpc_edit_lot', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, mocks);
    await page.evaluate(() => { try { localStorage.setItem('op-name', 'ทดสอบ'); } catch (e) {} });
    await goView(page, 'stk'); await page.waitForTimeout(600);
    await page.evaluate(() => document.querySelector('button[data-ed]').click()); await page.waitForTimeout(300);
    t.eq(await page.inputValue('#ed-exp'), '2027-04-16', 'prefill');
    await page.fill('#ed-exp', '2030-05-06');
    await page.evaluate(() => document.getElementById('ed-submit').click()); await page.waitForTimeout(700);
    let c = calls.filter(x => x.name === 'rpc_edit_lot'); t.eq(c.length, 1); t.eq(c[0].body.p.expire, '2030-05-06'); t.eq(c[0].body.p.seq, 7);
    await page.evaluate(() => document.querySelector('button[data-ed]').click()); await page.waitForTimeout(300);
    await page.fill('#ed-exp', ''); await page.evaluate(() => document.getElementById('ed-submit').click()); await page.waitForTimeout(700);
    c = calls.filter(x => x.name === 'rpc_edit_lot'); t.eq(c.length, 2); t.eq(c[1].body.p.expire, '');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
