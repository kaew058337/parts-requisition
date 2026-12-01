const { openApp } = require('../lib/harness'), t = require('../lib/assert');
module.exports = [
  ['เปิดแอปได้ ไม่มี error และมีฟอร์มเบิก 1 รายการ', async (b) => {
    const { page, errors, ctx } = await openApp(b);
    t.eq(await page.locator('#r-items .item').count(), 1);
    t.eq(errors.length, 0, errors.join(' / '));
    await ctx.close();
  }],
];
