-- จำหน่ายล็อตออกจากคลัง (ตั้งคงเหลือเป็น 0) จากหน้าแก้ไขพัสดุในคลัง
create or replace function public.rpc_writeoff_lot(p jsonb) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare lot record; r receipts; seq_ bigint := nullif(p->>'seq','')::bigint; why text := btrim(coalesce(p->>'reason',''));
begin
  perform fn_lock();
  select * into lot from v_lots where seq = seq_ and remain > 0;
  if not found then raise exception 'ไม่พบพัสดุในคลัง (อาจถูกจ่ายไปแล้ว) กรุณารีเฟรช'; end if;
  select * into r from receipts where seq = seq_;
  update receipts set qty = lot.issued + lot.loan_out where seq = seq_;
  perform fn_log(p->>'by', 'จำหน่ายล็อตในคลัง', lot.doc_no,
    concat_ws(' | ', r.part_no, nullif(r.serial_no,''), 'จำนวน ' || fn_qtytxt(lot.remain) || ' → 0', 'ที่เก็บ ' || coalesce(nullif(r.location,''),'(ว่าง)'), nullif(why,'')));
  return jsonb_build_object('ok', true, 'was', lot.remain);
end $$;
grant execute on function public.rpc_writeoff_lot(jsonb) to anon;
