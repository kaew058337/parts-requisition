const A = require('assert');
module.exports = {
  eq: (a, b, m) => A.strictEqual(a, b, m),
  ok: (v, m) => A.ok(v, m),
  has: (arr, pred, m) => A.ok(arr.some(pred), m || 'ไม่พบรายการที่ต้องการ'),
};
