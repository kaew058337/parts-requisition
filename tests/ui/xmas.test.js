const { openApp } = require('../lib/harness'), t = require('../lib/assert');
module.exports = [
  ['ธีมคริสต์มาส: เปิดถึงสิ้นวัน 10 ม.ค. 2570 แล้วปิดเอง', async (b) => {
    const { page, ctx, errors } = await openApp(b);
    const on = d => page.evaluate(d => window.applyXmas(Date.parse(d)), d);
    t.eq(await on('2027-01-10T23:59:00+07:00'), true);
    t.eq(await on('2027-01-11T00:01:00+07:00'), false);
    t.eq(await page.evaluate(() => document.documentElement.hasAttribute('data-xmas')), false);
    t.eq(await page.evaluate(() => getComputedStyle(document.querySelector('.xm-snow') || document.body).display === 'none' || !document.querySelector('.xm-snow')), true);
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
