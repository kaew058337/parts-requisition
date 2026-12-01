const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const issHist = { headers: ['ลำดับจ่าย', 'วันที่จ่าย', 'เลขเอกสารการเบิก', 'ลำดับรับ (อ้างอิง)', 'Part number', 'ชื่อพัสดุ', 'serial number', 'จำนวน', 'หน่วยนับ', 'TAIL No.', 'ช่าง', 'หมายเหตุ', 'ผู้บันทึก'],
  rows: [['126', '30/11/2569', '008151069', '5', 'P1', 'ITEM', '', '1', 'EA', 'T9', 'สมชาย', '', 'x'], ['127', '30/11/2569', 'โอนเข้าใบเบิก', '5', 'P2', 'ITEM2', '', '1', 'EA', '', '', '', 'x'], ['128', '1/1/2560', 'ประวัติเดิม', '5', 'P3', 'ITEM3', '', '1', 'EA', '', 'ช่าง', '', 'x']],
  paid: [true, false, true], skipped: 0 };
const reqHist = { headers: ['ลำดับ', 'หมายเลขการเบิก', 'Part number', 'ชื่อ', 'จำนวน', 'หน่วยนับ', 'วันที่เบิก', 'วันที่จ่าย', 'เครื่อง', 'ความเร่งด่วน', 'ข้อขัดข้อง', 'ยศผู้เบิก', 'ชื่อ-สกุลผู้เบิก', 'ตำแหน่งผู้เบิก', 'ประเภทพัสดุ'],
  rows: [['1', '008151069', 'P1', 'ITEM', '1', 'EA', '1/11/2569', '30/11/2569', 'M1', 'เบิกธรรมดา', '', '', 'ก', '', 'LRU'], ['2', '008151070', 'P2', 'ITEM2', '1', 'EA', '1/11/2569', 'ค้างจ่าย', 'M1', 'เบิกธรรมดา', '', '', 'ก', '', 'SP'], ['3', '008151071', 'P3', 'ITEM3', '1', 'EA', '1/11/2569', 'ยกเลิก', 'M1', 'เบิกธรรมดา', '', '', 'ก', '', 'SP']],
  paid: [true, false, false], skipped: 0 };
const mocks = { rpc_get_history: (b) => (b.p_kind === 'iss' ? issHist : reqHist), rpc_edit_issue: { ok: true, changed: 1 }, rpc_set_doc_type: { ok: true, req: 1, rcv: 1, type: 'SP' } };
const hist = async (page, k) => { await goView(page, 'his'); await page.waitForTimeout(300); await page.evaluate(k => document.querySelector('button[data-k=' + k + ']').click(), k); await page.waitForTimeout(700); };
module.exports = [
  ['แท็บจ่าย: ปุ่มแก้ไขขึ้นเฉพาะแถวจ่ายให้ช่างจริง (ไม่ขึ้นที่โอนเข้าใบเบิก/ประวัติเดิม)', async (b) => {
    const { page, ctx } = await openApp(b, mocks); await hist(page, 'iss');
    t.eq(await page.locator('button[data-ei]').count(), 1); await ctx.close();
  }],
  ['แก้ไขการจ่าย: ฟอร์มเติมค่าเดิม และส่ง rpc_edit_issue ถูกต้อง', async (b) => {
    const { page, ctx, calls, errors } = await openApp(b, mocks); await hist(page, 'iss');
    await page.evaluate(() => document.querySelector('button[data-ei]').click());
    const v = await page.evaluate(() => ['ei-date', 'ei-tech', 'ei-tail', 'ei-note'].map(i => document.getElementById(i).value));
    t.eq(v.join('|'), '2026-11-30|สมชาย|T9|');
    await page.fill('#ei-tail', 'T10'); await page.evaluate(() => document.getElementById('ei-submit').click()); await page.waitForTimeout(500);
    const c = calls.filter(x => x.name === 'rpc_edit_issue'); t.eq(c.length, 1);
    t.eq(c[0].body.p.seq, '126'); t.eq(c[0].body.p.tail, 'T10'); t.eq(c[0].body.p.date, '2026-11-30');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['แท็บใบเบิก: ปุ่มเปลี่ยนประเภทขึ้นทั้งจ่ายแล้ว/ค้างจ่าย แต่ไม่ขึ้นที่ใบยกเลิก', async (b) => {
    const { page, ctx } = await openApp(b, mocks); await hist(page, 'req');
    t.eq(await page.locator('button[data-ty]').count(), 2); await ctx.close();
  }],
  ['เปลี่ยนประเภท: เปิดด้วยประเภทปัจจุบัน และส่ง rpc_set_doc_type ถูกต้อง', async (b) => {
    const { page, ctx, calls } = await openApp(b, mocks); await hist(page, 'req');
    await page.evaluate(() => document.querySelector('button[data-ty]').click());
    t.eq(await page.inputValue('#ty-type'), 'LRU');
    await page.selectOption('#ty-type', 'SP'); await page.evaluate(() => document.getElementById('ty-submit').click()); await page.waitForTimeout(500);
    const c = calls.filter(x => x.name === 'rpc_set_doc_type'); t.eq(c.length, 1);
    t.eq(c[0].body.p.docNo, '008151069'); t.eq(c[0].body.p.type, 'SP'); await ctx.close();
  }],
];
