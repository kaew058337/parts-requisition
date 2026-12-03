-- ชุดทดสอบฐานข้อมูล: รันทั้งไฟล์ใน Supabase SQL editor (หรือผ่าน MCP execute_sql)
-- ทุกอย่างจบด้วย raise exception จึงถูก ROLLBACK เสมอ -> ไม่แตะข้อมูลจริง
-- ผลลัพธ์: error ข้อความขึ้นต้น "TESTS PASSED n" = ผ่านหมด / "TEST FAILED: ..." = ไม่ผ่าน
-- ทดสอบที่ต้องใช้ข้อมูลจริงในตาราง จะข้ามเองถ้าไม่มีข้อมูลตัวอย่าง (นับเป็น skipped)
do $$
declare n int := 0; sk int := 0; res jsonb; d text; s bigint; a text; b text; c int; pt text; pp text; c0 numeric; c1 numeric;
begin
  -- 1) bootstrap ส่ง parts พร้อมฟิลด์ type
  res := rpc_get_bootstrap();
  if res->'parts' is null or jsonb_typeof(res->'parts') <> 'array' then raise exception 'TEST FAILED: bootstrap ไม่มี parts'; end if;
  if jsonb_array_length(res->'parts') > 0 and not (res->'parts'->0 ? 'type') then raise exception 'TEST FAILED: parts ไม่มีฟิลด์ type'; end if;
  if exists (select 1 from jsonb_array_elements(res->'parts') e where e->>'type' not in ('','LRU','SP')) then raise exception 'TEST FAILED: type ต้องเป็น LRU/SP/ว่าง (ตัด TCI แล้ว)'; end if;
  n := n + 1;

  -- 2) เปลี่ยนประเภทใบเบิกที่จ่ายแล้ว -> requisitions + receipts ตรงกัน
  select doc_no into d from requisitions r where not cancelled and pay_date is not null and exists (select 1 from receipts x where x.doc_no = r.doc_no) limit 1;
  if d is null then sk := sk + 1; else
    res := rpc_set_doc_type(jsonb_build_object('docNo', d, 'type', 'LRU(TCI)', 'by', 'test'));
    select string_agg(distinct item_type, ',') into a from requisitions where doc_no = d;
    select string_agg(distinct item_type, ',') into b from receipts where doc_no = d and source in ('ใบเบิก','รับก่อนเบิก');
    if a <> 'LRU(TCI)' or b <> 'LRU(TCI)' then raise exception 'TEST FAILED: set_doc_type ไม่ตรงกัน req=% rcv=%', a, b; end if;
    n := n + 1;
  end if;
  begin perform rpc_set_doc_type(jsonb_build_object('docNo', coalesce(d,'000000000'), 'type', 'XX', 'by', 'test')); raise exception 'TEST FAILED: ประเภทผิดต้องถูกปฏิเสธ';
  exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
  n := n + 1;

  -- 3) แก้การจ่าย: แก้วันที่/ช่าง/TAIL/หมายเหตุ และ pay_date ของใบเบิกเปลี่ยนตาม
  select seq into s from issues where technician <> '' and doc_no ~ '^\d{9}$' order by seq desc limit 1;
  if s is null then sk := sk + 1; else
    res := rpc_edit_issue(jsonb_build_object('seq', s, 'date', to_char(fn_today() - 2, 'YYYY-MM-DD'), 'tail', 'TT1', 'tech', 'ช่างทดสอบ', 'note', 'หมายเหตุทดสอบ', 'by', 'test'));
    select issue_date::text || '|' || tail_no || '|' || technician || '|' || note into a from issues where seq = s;
    if a <> to_char(fn_today() - 2, 'YYYY-MM-DD') || '|TT1|ช่างทดสอบ|หมายเหตุทดสอบ' then raise exception 'TEST FAILED: edit_issue ค่าไม่ตรง %', a; end if;
    -- ไม่เปลี่ยนอะไร -> changed = 0
    res := rpc_edit_issue(jsonb_build_object('seq', s, 'date', to_char(fn_today() - 2, 'YYYY-MM-DD'), 'tail', 'TT1', 'tech', 'ช่างทดสอบ', 'note', 'หมายเหตุทดสอบ', 'by', 'test'));
    if (res->>'changed')::int <> 0 then raise exception 'TEST FAILED: ไม่เปลี่ยนอะไรต้อง changed=0'; end if;
    -- วันที่อนาคต / ช่างว่าง ต้องถูกปฏิเสธ
    begin perform rpc_edit_issue(jsonb_build_object('seq', s, 'date', to_char(fn_today() + 3, 'YYYY-MM-DD'), 'tech', 'x', 'by', 't')); raise exception 'TEST FAILED: วันที่อนาคตต้องถูกปฏิเสธ';
    exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
    begin perform rpc_edit_issue(jsonb_build_object('seq', s, 'tech', '', 'by', 't')); raise exception 'TEST FAILED: ช่างว่างต้องถูกปฏิเสธ';
    exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
    n := n + 3;
  end if;
  -- แถวโอนเข้าใบเบิก (ไม่มีช่าง) ต้องแก้ไม่ได้
  select seq into s from issues where technician = '' and doc_no <> 'จ่ายตรง' limit 1;
  if s is null then sk := sk + 1; else
    begin perform rpc_edit_issue(jsonb_build_object('seq', s, 'tech', 'x', 'by', 't')); raise exception 'TEST FAILED: แถวโอนต้องแก้ไม่ได้';
    exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
    n := n + 1;
  end if;

  -- 4) รายงานสิ้นเปลืองรายเดือน: มี 4 ชีท และแต่ละแถวมี doc/part/qty/price/total
  res := rpc_get_monthly_report(jsonb_build_object('ym', to_char(fn_today(), 'YYYY-MM')));
  if not (res->'sheets' ?& array['LRU','LRU(TCI)','SP','SP(TCI)']) then raise exception 'TEST FAILED: รายงานต้องมี 4 ชีท'; end if;
  select count(*) into c from (select e from jsonb_each(res->'sheets') s, jsonb_array_elements(s.value) e where not (e ?& array['part','name','qty','unit','price','total','doc'])) z;
  if c > 0 then raise exception 'TEST FAILED: รายงานมีแถวที่ฟิลด์ไม่ครบ % แถว', c; end if;
  n := n + 1;

  -- 5) กติกาข้อมูล: ใบเบิกที่ไม่ยกเลิกต้องมีประเภทตามที่อนุญาต, ไม่มี S/N ซ้ำภายใน P/N เดียวกัน
  if exists (select 1 from requisitions where item_type not in ('LRU','SP','LRU(TCI)','SP(TCI)')) then raise exception 'TEST FAILED: พบประเภทพัสดุนอกรายการ'; end if;
  select count(*) into c from (select part_no, upper(serial_no) from receipts where serial_no <> '' group by 1, 2 having count(*) > 1) z;   -- S/N ซ้ำข้าม P/N ได้ แต่ใน P/N เดียวกันต้องไม่ซ้ำ
  if c > 0 then raise exception 'TEST FAILED: พบ S/N ซ้ำใน P/N เดียวกัน % ค่า', c; end if;
  n := n + 1;

  -- 6) รูปพัสดุหลายรูป: ต้องมีรูปหลักก่อน, ช่องเสริมมีแค่ 1-2, เปลี่ยนรูปคืน path เดิม, ลบรูปหลักแล้วรูปเสริมขึ้นแทน
  insert into part_photos(part_no,path) values ('TEST-PHOTO','main1');
  begin perform rpc_set_part_photo_more(jsonb_build_object('part','NO-MAIN','path','x','idx',1)); raise exception 'TEST FAILED: ไม่มีรูปหลักต้องปฏิเสธ';
  exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
  begin perform rpc_set_part_photo_more(jsonb_build_object('part','TEST-PHOTO','path','x','idx',3)); raise exception 'TEST FAILED: ช่อง 3 ต้องปฏิเสธ';
  exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
  perform rpc_set_part_photo_more(jsonb_build_object('part','TEST-PHOTO','path','e1','idx',1));
  perform rpc_set_part_photo_more(jsonb_build_object('part','TEST-PHOTO','path','e2','idx',2));
  if jsonb_array_length(rpc_get_part_photos()->'TEST-PHOTO'->'more') <> 2 then raise exception 'TEST FAILED: ต้องมีรูปเสริม 2'; end if;
  res := rpc_set_part_photo_more(jsonb_build_object('part','TEST-PHOTO','path','e1b','idx',1));
  if res->>'old' <> 'e1' then raise exception 'TEST FAILED: เปลี่ยนรูปต้องคืน path เดิม'; end if;
  res := rpc_delete_part_photo(jsonb_build_object('part','TEST-PHOTO'));
  select path into pp from part_photos where part_no='TEST-PHOTO';
  if res->>'old' <> 'main1' or pp <> 'e1b' then raise exception 'TEST FAILED: ลบรูปหลักต้องเลื่อนรูปเสริมขึ้น'; end if;
  n := n + 1;

  -- 7) แก้จำนวนที่รับ: ล็อตจ่ายหมดแล้วต้องแก้ได้, ลดต่ำกว่าที่จ่ายต้องถูกปฏิเสธ, syncReq แก้ใบเบิกและเก็บ orig_qty
  select l.seq, l.qty, l.issued, x.doc_no into s, c0, c1, d from v_lots l join receipts x on x.seq = l.seq
   where l.issued >= 2 and l.remain <= 0 and l.loan_out = 0 and x.serial_no = '' and x.source = 'ใบเบิก' and x.note !~ 'แยกจากลำดับรับ' limit 1;
  if s is null then sk := sk + 1; else
    begin perform rpc_edit_receipt_qty(jsonb_build_object('seq', s, 'qty', c1 - 1, 'by', 't')); raise exception 'TEST FAILED: ลดต่ำกว่าที่จ่ายต้องปฏิเสธ';
    exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
    res := rpc_edit_receipt_qty(jsonb_build_object('seq', s, 'qty', c0 + 1, 'syncReq', true, 'by', 't'));
    if (res->>'remain')::numeric <> 1 then raise exception 'TEST FAILED: แก้จำนวนรับแล้วคงเหลือต้องเป็น 1 ได้ %', res; end if;
    if (res->>'reqSynced')::boolean and not exists (select 1 from requisitions where doc_no = d and qty = c0 + 1 and orig_qty is not null) then raise exception 'TEST FAILED: syncReq ต้องแก้ใบเบิกและเก็บ orig_qty'; end if;
    n := n + 2;
  end if;

  -- 8) พัสดุคอนซูม: P/N ที่อยู่กลุ่ม คอนซูม/สารเคมี ไม่มีวันครบกำหนด (due = null) และไม่นับเกินกำหนด ; ของทั่วไปยังมี due
  select q.part_no into pt from requisitions q where not q.cancelled and q.doc_no ~ '^\d{9}$' and q.part_no <> '' and q.req_date is not null
     and exists (select 1 from receipts x where x.part_no = q.part_no and x.item_group = '') limit 1;
  if pt is null then sk := sk + 1; else
    if (select due from v_req_status where part_no = pt order by seq desc limit 1) is null then raise exception 'TEST FAILED: ของทั่วไปต้องมี due'; end if;
    update receipts set item_group = 'คอนซูม' where part_no = pt;
    if (select due from v_req_status where part_no = pt order by seq desc limit 1) is not null then raise exception 'TEST FAILED: คอนซูมต้องไม่มี due'; end if;
    if exists (select 1 from jsonb_array_elements(rpc_get_kpi('{}'::jsonb)->'topOverdue') e where e->>'part' = pt) then raise exception 'TEST FAILED: คอนซูมต้องไม่ขึ้นเกินกำหนด'; end if;
    perform rpc_get_dashboard(''); perform rpc_get_pending_receive();
    begin perform rpc_edit_lot(jsonb_build_object('seq', (select seq from v_lots where part_no = pt limit 1), 'group', 'ผิด', 'by', 't')); raise exception 'TEST FAILED: กลุ่มผิดต้องถูกปฏิเสธ';
    exception when others then if sqlerrm like 'TEST FAILED%' then raise; end if; end;
    n := n + 1;
  end if;

  raise exception 'TESTS PASSED % (ข้าม % เพราะไม่มีข้อมูลตัวอย่าง) — rollback แล้ว', n, sk;
end $$;
