const { openApp } = require('../lib/harness'), t = require('../lib/assert');
module.exports = [
  ['เปิดแอปค้างข้ามวัน: ช่องวันที่ค่าเริ่มต้นเลื่อนเป็นวันนี้ ค่าที่ผู้ใช้เลือกเองไม่เปลี่ยน', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_bootstrap: { today: '2020-01-01', parts: [], users: [], receivers: [], techs: [] } });
    await page.waitForTimeout(1200);
    await page.evaluate(() => { document.getElementById('p-date').value = '2020-01-01'; document.getElementById('bt-date').value = '2019-05-05'; document.body.click(); });
    const now = new Date(Date.now() + 7 * 3600000).toISOString().slice(0, 10);
    t.eq(await page.$eval('#p-date', e => e.value), now);
    t.eq(await page.$eval('#bt-date', e => e.value), '2019-05-05');
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
