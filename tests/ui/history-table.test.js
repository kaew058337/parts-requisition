const { openApp, goView } = require('../lib/harness'), t = require('../lib/assert');
const H = ['ลำดับรับ', 'เลขเอกสารการเบิก', 'card ID', 'Part number', 'ชื่อพัสดุ', 'serial number', 'ประเภทพัสดุ', 'จำนวน', 'หน่วยนับ', 'ราคา/หน่วย', 'ราคารวม', 'COND', 'วันที่แจ้ง', 'ความเร่งด่วน', 'วันกำหนดส่งพัสดุ', 'วันที่รับ', 'วันที่เกิน', 'TAIL No.', 'TCI', 'วันหมดอายุ', 'ที่เก็บ', 'ผู้รับ', 'หมายเหตุ', 'แหล่งที่มา', 'อ้างอิง', 'กลุ่ม'];
const row = (seq, doc, part) => { const r = H.map(() => ''); r[0] = seq; r[1] = doc; r[3] = part; r[4] = 'ชื่อ ' + part; r[6] = 'SP'; r[7] = '4'; r[23] = 'ใบเบิก'; return r; };
const mocks = { rpc_get_history: { headers: H, rows: [row('10', '008151069', 'P1'), row('11', '008151070', 'P2')], paid: [true, false], skipped: 0 } };
const open = async (page) => { await goView(page, 'his'); await page.waitForTimeout(300); await page.evaluate(() => document.querySelector('button[data-k=rcv]').click()); await page.waitForTimeout(700); };
module.exports = [
  ['ประวัติ: จอคอมแสดงเป็นตาราง มีปุ่มแก้ไขในแถว', async (b) => {
    const { page, ctx, errors } = await openApp(b, mocks, { viewport: { width: 1400, height: 900 } }); await open(page);
    t.eq(await page.locator('#h-list table.dt tbody tr').count(), 2);
    t.eq(await page.locator('#h-list .dt-acts button[data-eq]').count() > 0, true);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['ประวัติ: มือถือยังเป็นการ์ด', async (b) => {
    const { page, ctx } = await openApp(b, mocks); await open(page);
    t.eq(await page.locator('#h-list table.dt').count(), 0); await ctx.close();
  }],
];
