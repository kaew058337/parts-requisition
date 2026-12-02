const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
async function app(b, photos) {
  const o = await openApp(b, { rpc_get_part_photos: photos, rpc_set_part_photo_more: { ok: true, old: null }, rpc_delete_part_photo_more: { ok: true, old: 'x2' }, rpc_delete_part_photo: { ok: true, old: 'k1' } });
  o.storage = [];
  await o.page.route('**/storage/v1/**', r => { o.storage.push(r.request().method() + ' ' + new URL(r.request().url()).pathname); r.fulfill({ status: 200, contentType: 'application/json', headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*' }, body: '{}' }); });
  await o.page.evaluate(() => { const i = document.createElement('img'); i.id = 'tst'; i.setAttribute('data-pz', 'AAA'); i.style.cssText = 'width:20px;height:20px;position:fixed;top:0;left:0;z-index:99999'; document.body.appendChild(i); });
  await o.page.evaluate(() => document.getElementById('tst').click()); await o.page.waitForTimeout(300);
  return o;
}
const strip = (p) => p.locator('#pz-strip img').count();
module.exports = [
  ['รูปเดียว: เห็นปุ่มเพิ่มรูป ไม่มีแถบรูปย่อ', async (b) => {
    const { page, ctx } = await app(b, { AAA: { p: 'k1', t: 1, more: [] } });
    t.eq(await page.locator('#pz-add').isVisible(), true); t.eq(await strip(page), 0); await ctx.close();
  }],
  ['เพิ่มรูปที่ 2: อัปโหลด 2 ไฟล์ + เรียก rpc_set_part_photo_more ช่อง 1 + แถบรูปย่อขึ้น 2 รูป', async (b) => {
    const { page, ctx, calls, storage, errors } = await app(b, { AAA: { p: 'k1', t: 1, more: [] } });
    const [fc] = await Promise.all([page.waitForEvent('filechooser'), page.click('#pz-add')]);
    await fc.setFiles({ name: 'a.png', mimeType: 'image/png', buffer: PNG }); await page.waitForTimeout(500);
    await page.click('#pp-save'); await page.waitForTimeout(1200);
    const c = calls.filter(x => x.name === 'rpc_set_part_photo_more'); t.eq(c.length, 1); t.eq(c[0].body.p.idx, 1); t.eq(c[0].body.p.part, 'AAA');
    t.eq(storage.filter(s => s.startsWith('POST')).length, 2);
    t.eq(await strip(page), 2); t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
  ['ครบ 3 รูป: ปุ่มเพิ่มรูปหาย', async (b) => {
    const { page, ctx } = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }, { i: 2, p: 'x3', t: 1 }] } });
    t.eq(await page.locator('#pz-add').isVisible(), false); t.eq(await strip(page), 3); await ctx.close();
  }],
  ['ลบรูปเสริม: เรียก rpc_delete_part_photo_more ถูกช่อง และลบไฟล์ใน storage', async (b) => {
    const { page, ctx, calls, storage } = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }] } });
    await page.locator('#pz-strip img').nth(1).click(); page.once('dialog', d => d.accept());
    await page.click('#pz-del'); await page.waitForTimeout(700);
    const c = calls.filter(x => x.name === 'rpc_delete_part_photo_more'); t.eq(c.length, 1); t.eq(c[0].body.p.idx, 1);
    t.ok(storage.some(s => s.startsWith('DELETE')), 'ต้องลบไฟล์ใน storage'); t.eq(await strip(page), 0); await ctx.close();
  }],
  ['ลบรูปหลักที่มีรูปเสริม: รูปเสริมขึ้นเป็นรูปหลักแทน (ยังเหลือ 1 รูป)', async (b) => {
    const { page, ctx, calls } = await app(b, { AAA: { p: 'k1', t: 1, more: [{ i: 1, p: 'x2', t: 1 }] } });
    page.once('dialog', d => d.accept()); await page.click('#pz-del'); await page.waitForTimeout(700);
    t.eq(calls.filter(x => x.name === 'rpc_delete_part_photo').length, 1);
    t.eq(await page.locator('#pz-bg.on').count(), 1); t.eq(await page.locator('#pz-img').getAttribute('src').then(s => /x2\.jpg/.test(s)), true); await ctx.close();
  }],
];
