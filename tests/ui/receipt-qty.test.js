const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const H = ['ลำดับรับ', 'เลขเอกสารการเบิก', 'card ID', 'Part number', 'ชื่อพัสดุ', 'serial number', 'ประเภทพัสดุ', 'จำนวน', 'หน่วยนับ', 'ราคา/หน่วย', 'ราคารวม', 'COND', 'วันที่แจ้ง', 'ความเร่งด่วน', 'วันกำหนดส่งพัสดุ', 'วันที่รับ', 'วันที่เกิน', 'TAIL No.', 'TCI', 'วันหมดอายุ', 'ที่เก็บ', 'ผู้รับ', 'หมายเหตุ', 'แหล่งที่มา', 'อ้างอิง', 'กลุ่ม'];
const row = (seq, doc, part, serial, src) => { const r = H.map(() => ''); r[0] = seq; r[1] = doc; r[2] = 'No.1'; r[3] = part; r[4] = 'ชื่อ ' + part; r[5] = serial; r[6] = 'SP'; r[7] = '4'; r[8] = 'EA'; r[23] = src; return r; };
const hist = { headers: H, rows: [row('10', '008151069', 'P1', '', 'ใบเบิก'), row('11', '008151070', 'P2', 'SN1', 'ใบเบิก'), row('12', 'ประวัติเดิม', 'P3', '', 'ใบเบิก'), row('13', '', 'P4', '', 'ยอดยกมา')], paid: [true, false, false, false], skipped: 0 };
const mocks = { rpc_get_history: hist, rpc_edit_receipt_qty: { ok: true, changed: 1, qty: 3, reqSynced: true } };
const open = async (page) => { await goView(page, 'his'); await page.waitForTimeout(300); await page.evaluate(() => document.querySelector('button[data-k=rcv]').click()); await page.waitForTimeout(700); };
module.exports = [
  ['แท็บรับ: ปุ่มแก้จำนวนที่รับขึ้นแม้จ่ายหมดแล้ว แต่ไม่ขึ้นที่มี S/N และประวัติเดิม', async (b) => {
    const { page, ctx } = await openApp(b, mocks); await open(page);
    t.eq(await page.locator('button[data-eq]').count(), 2); await ctx.close();   // แถว 10 (จ่ายแล้ว) และ 13 (ยอดยกมา)
  }],
  ['แก้จำนวนที่รับ: ฟอร์มเติมค่าเดิม ส่งค่าใหม่ + ติ๊กแก้ใบเบิก ไปที่ rpc_edit_receipt_qty', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, mocks); await open(page);
    await page.evaluate(() => document.querySelector('button[data-eq]').click());
    t.eq(await page.inputValue('#eq-qty'), '4'); t.eq(await page.locator('#eq-sync-wrap').isVisible(), true);
    await page.fill('#eq-qty', '3'); await page.check('#eq-sync'); await page.evaluate(() => document.getElementById('eq-submit').click()); await page.waitForTimeout(600);
    const c = calls.filter(x => x.name === 'rpc_edit_receipt_qty'); t.eq(c.length, 1);
    t.eq(c[0].body.p.seq, '10'); t.eq(String(c[0].body.p.qty), '3'); t.eq(c[0].body.p.syncReq, true); t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['ยอดยกมา (ไม่มีใบเบิก): ไม่แสดงตัวเลือกแก้ใบเบิก', async (b) => {
    const { page, ctx } = await openApp(b, mocks); await open(page);
    await page.evaluate(() => document.querySelectorAll('button[data-eq]')[1].click());
    t.eq(await page.locator('#eq-sync-wrap').isVisible(), false); await ctx.close();
  }],
];
