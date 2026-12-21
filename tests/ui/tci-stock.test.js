const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const row = (o) => Object.assign({ part: 'P-100', name: 'VALVE', docNo: '001', type: 'SP(TCI)', urgency: 'เบิกธรรมดา', machine: '70201', qty: 2, got: 0, remain: 2, unit: 'EA', reqDate: '20/12/69', install: '30/12/69', daysLeft: 9, instLate: false, late: false, status: 'ค้างรับ', tai: null }, o);
const stock = [{ part: 'P-100', name: 'VALVE', unit: 'EA', qty: 2, lots: [{ seq: 1, free: true, serial: '', qty: 2, docNo: 'ยอดยกมา', type: 'SP', grp: '', location: '1D3-1' }] }];
async function openTj(b, tci) {
  const r = await openApp(b, { rpc_get_dashboard: { month: '2026-12', tci, tciSum: {}, kits: [] }, rpc_get_stock: stock });
  await r.page.waitForTimeout(1200);
  await r.page.evaluate(() => window.__tjOpen()); await r.page.waitForTimeout(900);
  return r;
}
module.exports = [
  ['งาน TCI: ค้างรับแต่ในคลังมีของอิสระพอ → อยู่กลุ่ม "รับแล้ว" มีป้าย "มีของในคลัง · รอติดตั้ง"', async (b) => {
    const { page, ctx, errors } = await openTj(b, [row({})]);
    const txt = await page.textContent('#tj-body');
    t.ok(txt.includes('มีของในคลัง · รอติดตั้ง'), 'ต้องมีป้าย');
    t.ok(txt.includes('1D3-1'), 'ต้องบอกที่เก็บ');
    t.eq(await page.$$eval('.tj-g.red', e => e.length), 0);
    t.eq(await page.$$eval('.tj-g.yel', e => e.length), 1);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['งาน TCI: สต็อกไม่พอ → ยังค้างรับ (แดง) พร้อมบอกว่าในคลังมีเท่าไร ; สองใบ P/N เดียวกันไม่นับสต็อกซ้ำ', async (b) => {
    const { page, ctx, errors } = await openTj(b, [row({ docNo: '001' }), row({ docNo: '002' })]);
    t.eq(await page.$$eval('.tj-g.yel .tj-lot', e => e.length), 1, 'ใบแรกใช้สต็อก 2 ชิ้นหมด');
    t.eq(await page.$$eval('.tj-g.red .dbx-tci', e => e.length), 1, 'ใบที่สองยังค้าง');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
