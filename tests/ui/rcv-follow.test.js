const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const row = (n, date, extra) => Object.assign({ row: n, docNo: 'D' + n, part: 'P-' + n, name: 'N' + n, qty: 2, unit: 'EA', date, machine: '70201', urgency: 'เบิกธรรมดา', issue: '', due: '01/01/2599', type: 'SP', received: 0, remain: 2, tai: null }, extra || {});
const list = [row(3, '01/01/2599'), row(2, '01/01/2560', { received: 1, remain: 1 }), row(1, '01/01/2550')];
module.exports = [
  ['ติดตามค้างรับ: เรียงค้างนานก่อน · กรองตามอายุ · ยกเลิกส่งลำดับบรรทัด · บางส่วนแล้วไม่มีปุ่มยกเลิก', async (b) => {
    const { page, ctx, errors, calls } = await openApp(b, { rpc_get_pending_receive: list, rpc_cancel_requisition: { ok: true } });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('nav button[data-v=rcv]').click()); await page.waitForTimeout(600);
    await page.click('#rf-tabs button[data-m=age]');
    t.eq(JSON.stringify(await page.$$eval('#c-list .doc', e => e.map(x => x.textContent))), '["D1","D2","D3"]');
    t.eq(await page.$$eval('#c-list .rf-cx', e => e.length), 2);
    await page.click('#rf-chips button[data-min="91"]');
    t.eq(await page.$$eval('#c-list .pcard', e => e.length), 2);
    await page.click('#c-list .rf-cx');
    await page.fill('#cx-reason', 'ทดสอบ');
    await page.click('#cx-submit'); await page.waitForTimeout(500);
    const c = calls.filter(x => x.name === 'rpc_cancel_requisition').pop();
    t.ok(c, 'ต้องเรียกยกเลิก'); const p = c.body.p || c.body;
    t.eq(p.docNo, 'D1'); t.eq(String(p.row), '1');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
