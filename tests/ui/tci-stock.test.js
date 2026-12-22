const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const useRow = { id: 5, docNo: '', part: 'P-100', name: 'VALVE', type: 'SP(TCI)', qty: 2, got: 2, remain: 0, unit: 'EA', reqDate: '', install: '30/12/69', daysLeft: 9, instLate: false, status: 'มีของในคลัง · รอติดตั้ง', urgency: '', machine: '70201', late: false, tai: null, noReq: true, sn: '', issue: '' };
const stock = [{ part: 'P-100', name: 'VALVE', unit: 'EA', qty: 2, lots: [{ seq: 1, free: true, serial: '', qty: 2, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: '1D3-1' }] }];
const inbox = [{ id: 7, part: 'P-100', name: 'VALVE', qty: 2, machine: '70201', install: '2026-12-30', installTh: '30 ธ.ค. 69', sn: '', itemType: 'SP(TCI)', issue: '', stock: 2 }];
module.exports = [
  ['งาน TCI: รายการที่ไม่ได้เบิก (ใช้ของคลัง) แสดงในกลุ่ม "รับแล้ว" พร้อมที่เก็บ', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_dashboard: { month: '2026-12', tci: [], tciSum: {}, kits: [] }, rpc_get_stock: stock, rpc_get_tci_stock_use: [useRow] });
    await page.waitForTimeout(1200);
    await page.evaluate(() => window.__tjOpen()); await page.waitForTimeout(900);
    const txt = await page.textContent('#tj-body');
    t.ok(txt.includes('มีของในคลัง · รอติดตั้ง'), 'ต้องมีป้าย'); t.ok(txt.includes('ไม่ได้เบิก'), 'บอกว่าไม่ได้เบิก'); t.ok(txt.includes('1D3-1'), 'ที่เก็บ');
    t.eq(await page.$$eval('.tj-g.yel .tj-lot', e => e.length), 1); t.eq(await page.$$eval('.tj-g.red', e => e.length), 0);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['TCI รอเบิก: ปุ่ม "ใช้ของในคลัง (ไม่เบิก)" ส่งรายการที่ติ๊กไปบันทึก', async (b) => {
    const { page, ctx, errors, calls } = await openApp(b, { rpc_get_tci_inbox: inbox, rpc_tci_inbox_use_stock: { used: 1 } });
    await page.waitForTimeout(1500);
    await page.evaluate(() => document.querySelector('nav button[data-v=stk]').click()); await page.waitForTimeout(300);
    await page.evaluate(() => document.querySelector('nav button[data-v=req]').click()); await page.waitForTimeout(800);
    page.on('dialog', d => d.accept());
    await page.click('#tci-use'); await page.waitForTimeout(600);
    const c = calls.filter(x => x.name === 'rpc_tci_inbox_use_stock').pop();
    t.ok(c, 'ต้องเรียกบันทึก'); t.eq(JSON.stringify((c.body.p || c.body).ids), '[7]');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['งาน TCI: รายการยังไม่ได้เบิก เลือกได้ว่าใช้ของคลัง (ระบุจำนวน) หรือไปเบิก ; เปลี่ยนใจกลับได้', async (b) => {
    const wait = Object.assign({}, useRow, { id: 9, wait: true, got: 0, status: 'ยังไม่ได้เบิก', stock: 1 });
    const { page, ctx, errors, calls } = await openApp(b, { rpc_get_dashboard: { month: '2026-12', tci: [], tciSum: {}, kits: [] }, rpc_get_stock: stock,
      rpc_get_tci_stock_use: [wait, Object.assign({}, useRow, { stock: 2 })], rpc_tci_inbox_use_stock: { used: 1 }, rpc_tci_inbox_return: { ok: true } });
    await page.waitForTimeout(1200);
    await page.evaluate(() => window.__tjOpen()); await page.waitForTimeout(900);
    t.eq(await page.$$eval('.tj-g.new .tj-lot', e => e.length), 1);
    t.eq(await page.inputValue('.tj-g.new .tj-q'), '1', 'ค่าเริ่มต้น = เท่าที่มีในคลัง');
    page.on('dialog', d => d.accept());
    await page.click('[data-tju="9"]'); await page.waitForTimeout(900);
    const u = calls.filter(x => x.name === 'rpc_tci_inbox_use_stock').pop();
    t.ok(u, 'ต้องเรียกใช้ของคลัง'); t.eq((u.body.p || u.body).qtys['9'], 1);
    t.ok(!(await page.isVisible('[data-tjr="5"]')), 'ปุ่มเปลี่ยนใจต้องซ่อนไว้ก่อน');
    await page.click('.tj-more summary');
    await page.click('[data-tjr="5"]'); await page.waitForTimeout(900);
    const r = calls.filter(x => x.name === 'rpc_tci_inbox_return').pop();
    t.ok(r, 'ต้องเรียกกลับไปรอเบิก'); t.eq((r.body.p || r.body).id, 5);
    await page.click('[data-tjb="9"]'); await page.waitForTimeout(600);
    t.eq(await page.evaluate(() => document.body.dataset.view), 'req');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
