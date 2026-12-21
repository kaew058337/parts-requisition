const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const inbox = [
  { id: 7, part: 'P-100', name: 'VALVE', qty: 3, machine: '70201', install: '2026-12-30', installTh: '30 ธ.ค. 69', sn: '', itemType: 'SP(TCI)', issue: '', stock: 1 },
  { id: 8, part: 'P-200', name: 'FILTER', qty: 2, machine: '70202', install: '2026-12-31', installTh: '31 ธ.ค. 69', sn: '', itemType: 'SP(TCI)', issue: '', stock: 0 },
];
module.exports = [
  ['TCI รอเบิก: ปรับจำนวนได้ + แสดงของในคลัง + ส่ง qtys ไปตอนออกใบเบิก', async (b) => {
    const { page, ctx, errors, calls } = await openApp(b, { rpc_get_tci_inbox: inbox, rpc_tci_inbox_issue: { docNo: '001', docs: [{ docNo: '001', part: 'P-100', name: 'VALVE', qty: 1, unit: 'EA', itemType: 'SP(TCI)', machine: '70201' }], count: 1 } });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('nav button[data-v=stk]').click()); await page.waitForTimeout(300);
    await page.evaluate(() => document.querySelector('nav button[data-v=req]').click()); await page.waitForTimeout(800);
    t.eq(JSON.stringify(await page.$$eval('#tci-list .tci-q', e => e.map(x => x.value))), '["3","2"]');
    t.ok((await page.textContent('#tci-list')).includes('ในคลังมีอยู่ 1'), 'ต้องแสดงของในคลัง');
    await page.fill('#tci-list .tci-q[data-id="7"]', '1');
    await page.evaluate(() => { var s = document.getElementById('r-fullname'); if (s && !s.value) { var o = document.createElement('option'); o.value = 'ทดสอบ'; o.textContent = 'ทดสอบ'; s.appendChild(o); s.value = 'ทดสอบ'; } });
    page.on('dialog', d => d.accept());
    await page.evaluate(() => document.querySelector('#tci-list input[value="8"]').click());   // ติ๊ก 8 ออก
    await page.click('#tci-issue'); await page.waitForTimeout(800);
    const c = calls.filter(x => x.name === 'rpc_tci_inbox_issue').pop();
    t.ok(c, 'ต้องเรียกออกใบเบิก');
    const p = c.body.p || c.body;
    t.eq(JSON.stringify(p.ids), '[7]'); t.eq(p.qtys['7'], 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['TCI รอเบิก: จำนวนเกินที่ตารางระบุ → ไม่ส่ง และแจ้งเตือน', async (b) => {
    const { page, ctx, calls } = await openApp(b, { rpc_get_tci_inbox: inbox });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('nav button[data-v=stk]').click()); await page.waitForTimeout(300);
    await page.evaluate(() => document.querySelector('nav button[data-v=req]').click()); await page.waitForTimeout(800);
    await page.fill('#tci-list .tci-q[data-id="7"]', '5');
    await page.evaluate(() => { var s = document.getElementById('r-fullname'); if (s && !s.value) { var o = document.createElement('option'); o.value = 'ทดสอบ'; s.appendChild(o); s.value = 'ทดสอบ'; } });
    await page.click('#tci-issue'); await page.waitForTimeout(500);
    t.eq(calls.filter(x => x.name === 'rpc_tci_inbox_issue').length, 0);
    await ctx.close();
  }],
];
