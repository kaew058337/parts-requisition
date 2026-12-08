const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const cell = (loc, row, col, items) => ({ loc, slot: row + col, row, col, defined: true, note: '', items: items || [] });
const it = (name, part) => ({ seq: Math.floor(Math.random() * 1e6), part, name, serial: '', qty: 2, unit: 'EA', type: 'SP', cond: '', doc: 'ยอดยกมา', kit: '' });
const MAP = { groups: [
  { name: 'Shelf 10', kind: 'shelf', cells: [
    cell('10A1', 'A', '1', [it('DUCT', 'D-1')]), cell('10B1-1', 'B', '1-1', [it('SWITCH', 'S-1')]), cell('10B1-2', 'B', '1-2'),
    cell('10B1-3', 'B', '1-3', [it('O-RING', 'OR-1')]), cell('10D2-1', 'D', '2-1', [it('O-RING', 'OR-2')]) ] },
  { name: 'Shelf 1', kind: 'shelf', cells: [cell('1A1-1', 'A', '1-1', [it('PACKING', 'P-1')])] },
  { name: 'A1', kind: 'dash', cells: [cell('A1-1', '', '', [it('BOLT', 'B-1')])] } ],
  unplaced: [], stats: { cells: 7, used: 5, empty: 2, items: 5, unplaced: 0, defined: 7 }, ts: Date.now() };
module.exports = [
  ['ผังห้อง 3D: เปิดแท็บ แตะตู้ เห็นชั้น ค้นหาแล้วเรืองแสง แตะช่องเปิดรายละเอียด', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_shelf_map: MAP });
    await page.evaluate(() => document.getElementById('shelf-btn').click()); await page.waitForTimeout(600);
    await page.click('#sm-tabs [data-v=room]'); await page.waitForTimeout(300);
    t.ok(await page.isVisible('#sm-room .rm-scene'));
    t.eq(await page.$$eval('#sm-room [data-cab]', e => e.length), 24);
    await page.fill('#sm-q', 'o-ring'); await page.waitForTimeout(300);
    t.eq(await page.$$eval('#sm-room [data-cab].hit', e => e.map(x => x.dataset.cab).join()), '10');
    await page.fill('#sm-q', ''); await page.waitForTimeout(200);
    await page.click('#sm-room [data-cab="10"]', { force: true }); await page.waitForTimeout(300);
    t.ok((await page.innerText('#sm-room .rm-bar')).includes('ตู้ 10'));
    t.eq(await page.$$eval('#sm-room [data-k]', e => e.length), 5);
    await page.fill('#sm-q', 'switch'); await page.waitForTimeout(300);
    t.eq(await page.$$eval('#sm-room [data-k].hit', e => e.map(x => x.dataset.k).join()), '10B1-1');
    await page.click('#sm-room [data-k="10B1-1"]', { force: true }); await page.waitForTimeout(300);
    t.ok((await page.innerText('#sc-body')).includes('SWITCH'));
    await page.evaluate(() => document.getElementById('sc-x').click());
    await page.click('#sm-room [data-back]'); await page.waitForTimeout(200);
    t.ok(await page.isVisible('#sm-room [data-m]'));
    await page.click('#sm-tabs [data-v=list]'); await page.waitForTimeout(200);
    t.ok(await page.isVisible('#sm-body'));
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
