const { openApp } = require('../lib/harness'), t = require('../lib/assert');
const cell=(loc,row,col,names)=>({loc,slot:row+col,row,col,defined:true,note:'',items:names.map((n,i)=>({seq:i+1,part:'P',name:n,serial:'',qty:1,unit:'EA',type:'SP',cond:'',doc:'x',kit:''}))});
const MAP={groups:[{name:'Shelf 24',kind:'shelf',cells:[cell('24C1','C','1',['AVIONICS']),cell('24C1-1','C','1-1',['IGNITOR'])]}],unplaced:[],stats:{cells:2,used:2,empty:0,items:2,unplaced:0,defined:2},ts:Date.now()};
module.exports = [
  ['ช่องธรรมดา 24C1 กับ 24C1-1 แยกกัน ทั้งแท็บรายการและห้อง 3D', async (b) => {
    const { page, ctx, errors } = await openApp(b, { rpc_get_shelf_map: MAP });
    await page.evaluate(() => document.getElementById('shelf-btn').click()); await page.waitForTimeout(600);
    for (const [k, w] of [['24C1', 'AVIONICS'], ['24C1-1', 'IGNITOR']]) {
      await page.evaluate(k => document.querySelector('#sm-body [data-k="' + k + '"]').click(), k); await page.waitForTimeout(300);
      t.ok((await page.innerText('#sc-body')).includes(w), k);
      await page.evaluate(() => document.getElementById('sc-x').click()); await page.waitForTimeout(200);
    }
    await page.click('#sm-tabs [data-v=room]'); await page.waitForTimeout(300);
    await page.evaluate(() => document.querySelector('#sm-room [data-cab="24"]').click()); await page.waitForTimeout(300);
    await page.evaluate(() => document.querySelector('#sm-room [data-k="24C1"]').click()); await page.waitForTimeout(300);
    t.ok((await page.innerText('#sc-body')).includes('AVIONICS'));
    t.eq(errors.length, 0, errors.join(' / ')); await ctx.close();
  }],
];
