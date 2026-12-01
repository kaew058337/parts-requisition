# ชุดทดสอบอัตโนมัติ

## 1) หน้าจอ + โครงสร้าง (รันในเครื่อง ไม่แตะข้อมูลจริง)
```
node tests/run.js            # รันทั้งหมด
node tests/run.js history    # รันเฉพาะไฟล์ที่ชื่อมีคำนี้ (เช่น autotype, history-edit, boot)
```
ต้องมี Node + Playwright (+ Chromium) และ Python 3 (ใช้ build หน้าเว็บ)

ขั้นตอนที่รัน:
1. `pages/index.html` ต้องตรงกับ `Index.html` (รัน `scripts/build_pages.py` ให้ แล้วเทียบ — ถ้าไม่ตรงแปลว่าลืม build)
2. syntax ของสคริปต์ในหน้าเว็บ และ `sw.js` มีเลขเวอร์ชัน
3. ทดสอบหน้าจอด้วย Chromium จริง โดยจำลอง RPC ของ Supabase (`tests/lib/harness.js`)

เพิ่มเทสต์ใหม่: สร้าง `tests/ui/ชื่อ.test.js` ที่ export อาร์เรย์ `[ชื่อเทสต์, async (browser)=>{…}]` ดูตัวอย่างใน `tests/ui/autotype.test.js`

## 2) ฐานข้อมูล (Supabase)
เปิด `tests/sql/db_tests.sql` แล้วรันทั้งไฟล์ใน Supabase SQL editor (หรือให้ Claude รันผ่าน MCP)
ไฟล์จบด้วย `raise exception` เสมอ จึง **rollback ทุกอย่าง ไม่แตะข้อมูลจริง**
- ข้อความ error `TESTS PASSED n …` = ผ่านทั้งหมด
- ข้อความ `TEST FAILED: …` = มีข้อที่ไม่ผ่าน บอกสาเหตุ
ทดสอบ: bootstrap/ประเภทพัสดุที่จำ, เปลี่ยนประเภทใบเบิก, แก้การจ่าย (และกรณีที่ต้องปฏิเสธ), รูปแบบรายงานสิ้นเปลือง, กติกาข้อมูล (ประเภทถูกต้อง, S/N ไม่ซ้ำใน P/N เดียวกัน)

## ยังไม่ครอบคลุม
- การสร้างไฟล์ Excel รายงานสิ้นเปลือง (ต้องโหลด ExcelJS จากอินเทอร์เน็ต)
- การพิมพ์ใบเบิก/ใบส่งคืน/แท็ก และสแกน QR ด้วยกล้อง
- LINE bot (Edge Function)
