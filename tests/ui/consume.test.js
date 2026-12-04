const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const data = { items: [
  { part: 'CH1', name: 'THINNER', unit: 'L', chem: true, remain: 2, used: 30, months: 6, rate: 5, need6: 30, min: null, est: null, suggested: 28, qty: 28, note: '', skip: false, low: false },
  { part: 'RAG1', name: 'ผ้า RAG', unit: 'KG', chem: false, remain: 1, used: 0, months: 0, rate: 0, need6: 0, min: 5, est: null, suggested: 4, qty: 4, note: '', skip: false, low: true }],
  extras: [{ id: 1, part: '', name: 'น้ำยาพิเศษ', unit: 'L', qty: 2, note: 'ช่างขอ' }] };
const mocks = { rpc_get_consume: data, rpc_save_consume_item: { ok: true }, rpc_save_consume_extra: { ok: true, id: 2 }, rpc_delete_consume_extra: { ok: true } };
const prep = (page) => page.evaluate(() => { try { localStorage.setItem('op-name', 'ทดสอบ'); } catch (e) {} });
const open = async (page) => { await page.evaluate(() => document.getElementById('cn-btn').click()); await page.waitForSelector('#cn-body .cn-it[data-cp]', { timeout: 8000 }); await page.waitForTimeout(200); };
module.exports = [
  ['เมนูคอนซูม: แสดงรายการประจำ+รายการที่จดเพิ่ม และปุ่มส่งนับจำนวนถูก', async (b) => {
    const { page, ctx, errors, calls } = await openApp(b, mocks); await prep(page); await open(page);
    const g = calls.find(x => x.name === 'rpc_get_consume'); t.ok(g && !(g.body && g.body.p), 'rpc_get_consume ไม่มีพารามิเตอร์ ต้องไม่ส่ง p');
    t.eq(await page.locator('#cn-body .cn-it[data-cp]').count(), 2);
    t.ok((await page.innerText('#cn-body')).includes('น้ำยาพิเศษ'));
    t.ok((await page.innerText('#cn-send')).includes('3 รายการ'));
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['แก้จำนวนเบิก: ค่าที่ต่างจากระบบประมาณ -> บันทึกเป็นค่าตั้งเอง ; เท่ากับที่ระบบประมาณ -> ล้างเป็นอัตโนมัติ', async (b) => {
    const { page, ctx, calls } = await openApp(b, mocks); await prep(page); await open(page);
    const q = page.locator('#cn-body .cn-it[data-cp="CH1"] .cn-qty');
    await q.fill('40'); await q.dispatchEvent('change'); await page.waitForTimeout(400);
    let c = calls.filter(x => x.name === 'rpc_save_consume_item'); t.eq(c.length, 1); t.eq(String(c[0].body.p.est), '40'); t.eq(c[0].body.p.part, 'CH1');
    await q.fill('28'); await q.dispatchEvent('change'); await page.waitForTimeout(400);
    c = calls.filter(x => x.name === 'rpc_save_consume_item'); t.eq(c[1].body.p.est, ''); await ctx.close();
  }],
  ['ส่งไปหน้าเบิก: นำทุกรายการ (ที่ติ๊กเบิก + ที่จดเพิ่ม) ไปเติมในฟอร์มเบิก ประเภท SP', async (b) => {
    const { page, ctx, errors } = await openApp(b, mocks); await prep(page); await open(page);
    await page.locator('#cn-body .cn-it[data-cp="RAG1"] .cn-inc').uncheck(); await page.waitForTimeout(300);
    t.ok((await page.innerText('#cn-send')).includes('2 รายการ'));
    await page.evaluate(() => document.getElementById('cn-send').click()); await page.waitForTimeout(500);
    t.eq(await page.locator('#r-items .item').count(), 2);
    t.eq(await page.locator('#r-items .item .f-part').first().inputValue(), 'CH1');
    t.eq(await page.locator('#r-items .item .f-qty').first().inputValue(), '28');
    t.eq(await page.locator('#r-items .item .f-name').nth(1).inputValue(), 'น้ำยาพิเศษ');
    t.eq(await page.locator('#r-items .item .f-type').first().inputValue(), 'SP');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['จดเพิ่มเอง: เพิ่มรายการส่ง rpc_save_consume_extra', async (b) => {
    const { page, ctx, calls } = await openApp(b, mocks); await prep(page); await open(page);
    t.eq(await page.locator('#cn-xn').isVisible(), false, 'ฟอร์มต้องซ่อนก่อนกดปุ่ม');
    await page.evaluate(() => document.getElementById('cn-addbtn').click());
    await page.fill('#cn-xn', 'เทปกาวพิเศษ'); await page.fill('#cn-xq', '5'); await page.fill('#cn-xu', 'ม้วน');
    await page.evaluate(() => document.getElementById('cn-xadd').click()); await page.waitForTimeout(500);
    const c = calls.filter(x => x.name === 'rpc_save_consume_extra'); t.eq(c.length, 1); t.eq(c[0].body.p.name, 'เทปกาวพิเศษ'); t.eq(String(c[0].body.p.qty), '5'); await ctx.close();
  }],
];
