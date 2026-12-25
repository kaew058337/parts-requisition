-- จำหน่ายล็อต: บันทึกเป็นรายการตัดออกใน issues (เดิมแก้ receipts.qty เป็น 0 ซึ่งติด check qty > 0)
-- technician เว้นว่าง จึงไม่ขึ้นในรายการส่งคืน/ประกัน ; ยกเลิกได้จากประวัติการจ่าย
create or replace function public.rpc_writeoff_lot(p jsonb) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare lot record; seq_ bigint := nullif(p->>'seq','')::bigint; why text := btrim(coalesce(p->>'reason',''));
begin
  perform fn_lock();
  select * into lot from v_lots where seq = seq_ and remain > 0;
  if not found then raise exception 'ไม่พบพัสดุในคลัง (อาจถูกจ่ายไปแล้ว) กรุณารีเฟรช'; end if;
  insert into issues(issue_date, doc_no, receipt_seq, part_no, name, serial_no, qty, unit, tail_no, technician, note, created_by)
  values (fn_today(), lot.doc_no, lot.seq, lot.part_no, lot.name, lot.serial_no, lot.remain, lot.unit, 'จำหน่าย', '',
          concat_ws(' | ', 'จำหน่ายออกจากคลัง', nullif(why,'')), btrim(coalesce(p->>'by','')));
  perform fn_log(p->>'by', 'จำหน่ายล็อตในคลัง', lot.doc_no,
    concat_ws(' | ', lot.part_no, nullif(lot.serial_no,''), 'จำนวน ' || fn_qtytxt(lot.remain) || ' → 0', 'ที่เก็บ ' || coalesce(nullif(lot.location,''),'(ว่าง)'), nullif(why,'')));
  return jsonb_build_object('ok', true, 'was', lot.remain);
end $$;
grant execute on function public.rpc_writeoff_lot(jsonb) to anon;
