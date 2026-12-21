-- 045: อนุญาตสถานะ 'ใช้ของคลัง' ใน tci_inbox (ลืมใน 044 → ปุ่มใช้ของในคลังขึ้น violates check constraint)
alter table tci_inbox drop constraint tci_inbox_status_check;
alter table tci_inbox add constraint tci_inbox_status_check check (status = any (array['รอเบิก','เบิกแล้ว','ลบทิ้ง','ใช้ของคลัง']));
