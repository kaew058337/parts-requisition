const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const stock = [{ part: 'SP1', name: 'BOLT', unit: 'EA', qty: 9, lots: [{ seq: 8, free: true, serial: '', qty: 9, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: 'A1' }] }];
const prep = async (page) => { await page.evaluate(() => { try { localStorage.setItem('op-name', 'ทดสอบ'); } catch (e) {} }); };
module.exports = [
  ['C-check: เครื่องที่อยู่ในรายการ จ่ายด่วนแล้ว TAIL เติม (c-check) ; เครื่องอื่นไม่เติม', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, { rpc_get_stock: stock, rpc_get_ccheck: [{ machine: '70205', since: '2026-12-01', note: '' }], rpc_issue_from_lot: { ok: true, direct: true } });
    await prep(page);
    for (const [m, want] of [['70205', '70205(c-check)'], ['70201', '70201']]) {
      await page.goto('https://app.test/?l=8'); await page.waitForSelector('#cq-bg.on');
      if (m === '70205') t.ok((await page.innerText('#cq-tail')).includes('อยู่ระหว่าง C-check'));
      await page.selectOption('#cq-tail', m); await page.fill('#cq-tech', 'ช่าง');
      await page.evaluate(() => document.getElementById('cq-submit').click()); await page.waitForTimeout(800);
      const c = calls.filter(x => x.name === 'rpc_issue_from_lot'); t.eq(c[c.length - 1].body.p.tail, want);
    }
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['C-check: เมนูในปุ่ม 3 ขีด กดเข้า/ออก C-check ส่งไป rpc_set_ccheck', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, { rpc_get_stock: stock, rpc_get_ccheck: [{ machine: '70205', since: '2026-12-01', note: '' }], rpc_set_ccheck: { ok: true } });
    await prep(page); await page.waitForTimeout(1500);
    await page.evaluate(() => document.getElementById('cc-btn').click()); await page.waitForTimeout(600);
    const txt = await page.innerText('#cc-body'); t.ok(txt.includes('70201') && txt.includes('70205'));
    t.ok(!txt.includes('FLY AWAY'), 'แสดงเฉพาะหมายเลขเครื่อง');
    await page.evaluate(() => document.querySelector('[data-cc="70203"]').click()); await page.waitForTimeout(600);
    let c = calls.filter(x => x.name === 'rpc_set_ccheck'); t.eq(c.length, 1); t.eq(c[0].body.p.machine, '70203'); t.eq(c[0].body.p.on, true);
    await page.evaluate(() => document.querySelector('[data-cc="70205"]').click()); await page.waitForTimeout(600);
    c = calls.filter(x => x.name === 'rpc_set_ccheck'); t.eq(c[1].body.p.machine, '70205'); t.eq(c[1].body.p.on, false);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
