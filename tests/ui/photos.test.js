const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
async function app(b, photos) {
  const o = await openApp(b, { rpc_get_part_photos: photos, rpc_set_part_photo_more: { ok: true, old: null }, rpc_delete_part_photo_more: { ok: true, old: 'x2' }, rpc_delete_part_photo: { ok: true, old: 'k1' } });
  o.storage = [];
  await o.page.route('**/storage/v1/**', r => { o.storage.push(r.request().method() + ' ' + new URL(r.request().url()).pathname); r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' }, body: '{}' }); });
  await o.page.evaluate(() => { const i = document.createElement('img'); i.id = 'tst'; i.setAttribute('data-pz', 'AAA'); i.style.cssText = 'width:20px;height:20px;position:fixed;top:0;left:0;z-index:99999'; document.body.appendChild(i); });
  await o.page.evaluate(() => document.getElementById('tst').click()); await o.page.waitForTimeout(300);
  o.edit = async () => { await o.page.click('#pz-edit'); await o.page.waitForTimeout(350); };
  return o;
}
const strip = (p) => p.locator('#pz-strip img').count();
module.exports = [
  ['รูปเดียว: ปุ่มซ่อนอยู่ กด แก้ไข แล้วลิ้นชักเลื่อนออก (เพิ่ม/เปลี่ยน/ลบ) กด เสร็จ แล้วซ่อนกลับ', async (b) => {
    const o = await app(b, { AAA: { p: 'k1', t: 1, more: [] } }); const { page, ctx } = o;
    t.eq(await page.locator('#pz-add').isVisible(), false, 'ปุ่มต้องซ่อนในลิ้นชักก่อนกดแก้ไข');
    t.eq(await page.locator('#pz-edit').isVisible(), true);
    await o.edit(); t.eq(await page.locator('#pz-add').isVisible(), true); t.eq(await strip(page), 0);
    await o.edit(); t.eq(await page.locator('#pz-add').isVisible(), false, 'กด เสร็จ แล้วลิ้นชักต้องปิด'); await ctx.close();
  }],
  ['เพิ่มรูปที่ 2: อัปโหลด 2 ไฟล์ + เรียก rpc_set_part_photo_more ช่อง 1 + แถบรูปย่อขึ้น 2 รูป', async (b) => {
    const o2 = await app(b, { AAA: { p: 'k1', t: 1, more: [] } }); const { page, ctx, calls, storage, errors } = o2; await o2.edit();
    const [fc] = await Promise.all([page.waitForEvent('filechooser'), page.click('#pz-add')]);
    await fc.setFiles({ name: 'a.png', mimeType: 'image/png', buffer: PNG }); await page.waitForTimeout(500);
    await page.click('#pp-save'); await page.waitForTimeout(1200);
    const c = calls.filter(x => x.name === 'rpc_set_part_photo_more'); t.eq(c.length, 1); t.eq(c[0].body.p.idx, 1); t.eq(c[0].body.p.part, 'AAA');
    t.eq(storage.filter(s => s.startsWith('POST')).length, 2);
    t.eq(await strip(page), 2); t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['ครบ 3 รูป: ปุ่มเพิ่มรูปหาย', async (b) => {
    const o3 = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }, { i: 2, p: 'x3', t: 1 }] } }); const { page, ctx } = o3; await o3.edit();
    t.eq(await page.locator('#pz-add').isVisible(), false); t.eq(await strip(page), 3); await ctx.close();
  }],
  ['ลบรูปเสริม: เรียก rpc_delete_part_photo_more ถูกช่อง และลบไฟล์ใน storage', async (b) => {
    const o4 = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }] } }); const { page, ctx, calls, storage } = o4;
    await page.locator('#pz-strip img').nth(1).click(); await o4.edit(); page.once('dialog', d => d.accept());
    await page.click('#pz-del'); await page.waitForTimeout(700);
    const c = calls.filter(x => x.name === 'rpc_delete_part_photo_more'); t.eq(c.length, 1); t.eq(c[0].body.p.idx, 1);
    t.ok(storage.some(s => s.startsWith('DELETE')), 'ต้องลบไฟล์ใน storage'); t.eq(await strip(page), 0); await ctx.close();
  }],
  ['ลบรูปหลักที่มีรูปเสริม: รูปเสริมขึ้นเป็นรูปหลักแทน (ยังเหลือ 1 รูป)', async (b) => {
    const o5 = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }] } }); const { page, ctx, calls } = o5; await o5.edit();
    page.once('dialog', d => d.accept()); await page.click('#pz-del'); await page.waitForTimeout(700);
    t.eq(calls.filter(x => x.name === 'rpc_delete_part_photo').length, 1);
    t.eq(await page.locator('#pz-bg.on').count(), 1); t.eq(await page.locator('#pz-img').getAttribute('src').then(s => /x2\.jpg/.test(s)), true); await ctx.close();
  }],
  ['ปัดซ้าย/ขวาที่รูปเพื่อเลื่อนดู (รูปที่ 1→2→1) และไม่เลยขอบ', async (b) => {
    const o = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }] } }); const { page, ctx, errors } = o;
    const swipe = (dx) => page.evaluate((dx) => { const el = document.getElementById('pz-img'); const T = (type, x) => { const tc = new Touch({ identifier: 1, target: el, clientX: x, clientY: 100 }); el.dispatchEvent(new TouchEvent(type, { touches: type === 'touchend' ? [] : [tc], changedTouches: [tc], bubbles: true, cancelable: true })); }; T('touchstart', 200); T('touchmove', 200 + dx); T('touchend', 200 + dx); }, dx);
    const sub = () => page.textContent('#pz-sub');
    t.ok((await sub()).includes('1/2'));
    await swipe(80); await page.waitForTimeout(400); t.ok((await sub()).includes('1/2'), 'รูปแรก ปัดขวาไม่ไปไหน');
    await swipe(-90); await page.waitForTimeout(400); t.ok((await sub()).includes('2/2'));
    await swipe(-90); await page.waitForTimeout(400); t.ok((await sub()).includes('2/2'), 'รูปสุดท้าย ปัดซ้ายไม่ไปไหน');
    await swipe(90); await page.waitForTimeout(400); t.ok((await sub()).includes('1/2'));
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
