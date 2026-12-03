-- 029: แก้จำนวนที่รับ (แม้ล็อตจ่ายหมดแล้ว) — จำนวนใหม่ต้องไม่น้อยกว่าที่จ่าย/ยืมออกไปแล้ว ; ราคารวมคำนวณเอง (generated)
-- syncReq=true -> แก้จำนวนในใบเบิกให้ตรงด้วย (เก็บค่าเดิมใน orig_qty) เมื่อมีบรรทัดใบเบิกที่ไม่ยกเลิกเพียงบรรทัดเดียว
create or replace function rpc_edit_receipt_qty(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare r receipts; lot record; nq numeric := fn_num(p->>'qty'); sync boolean := coalesce((p->>'syncReq')::boolean, false); b text := p->>'by';
        committed numeric; nreq int := 0; synced boolean := false;
begin
  perform fn_lock();
  select * into r from receipts where seq = nullif(p->>'seq','')::bigint;
  if not found then raise exception 'ไม่พบรายการรับ (อาจถูกยกเลิกไปแล้ว)'; end if;
  select * into lot from v_lots where seq = r.seq;
  if r.doc_no = 'ประวัติเดิม' then raise exception 'รายการนำเข้าจากประวัติเดิม แก้ไขไม่ได้'; end if;
  if r.source = 'คืนเข้าคลัง' then raise exception 'รายการรับคืนเข้าคลังแก้จำนวนที่นี่ไม่ได้ (ให้แก้ที่ใบส่งคืน)'; end if;
  if nq is null or not (nq > 0) then raise exception 'จำนวนต้องมากกว่า 0 (ถ้าจะยกเลิกทั้งรายการ ให้ใช้ ยกเลิกรายการนี้)'; end if;
  if r.serial_no <> '' and nq <> 1 then raise exception 'พัสดุที่มี S/N ต้องมีจำนวน 1'; end if;
  if r.note ~ '^แยกจากลำดับรับ' or position('| แยกจากลำดับรับ' in r.note) > 0
     or exists (select 1 from receipts x where x.seq <> r.seq and x.note ~ ('แยกจากลำดับรับ ' || r.seq || '(\D|$)')) then
    raise exception 'ล็อตนี้เกี่ยวข้องกับการแยก/ย้ายบางส่วน แก้จำนวนตรงนี้ไม่ได้ ให้ย้ายกลับก่อน'; end if;
  committed := coalesce(lot.issued, 0) + coalesce(lot.loan_out, 0);
  if nq < committed then raise exception 'จำนวนใหม่ % น้อยกว่าที่จ่าย/ยืมออกไปแล้ว % ต้องยกเลิกรายการจ่ายก่อน', fn_qtytxt(nq), fn_qtytxt(committed); end if;
  if nq = r.qty then return jsonb_build_object('ok', true, 'changed', 0); end if;
  update receipts set qty = nq where seq = r.seq;
  if sync and r.source = 'ใบเบิก' and r.doc_no <> '' then
    select count(*) into nreq from requisitions where doc_no = r.doc_no and part_no = r.part_no and not cancelled;
    if nreq = 1 then
      update requisitions set orig_qty = coalesce(orig_qty, qty), qty = nq where doc_no = r.doc_no and part_no = r.part_no and not cancelled;
      synced := true;
    end if;
  end if;
  perform fn_log(b, 'แก้จำนวนที่รับ', r.doc_no, concat_ws(' | ', r.part_no, r.name, 'ลำดับรับ ' || r.seq, 'จำนวน ' || fn_qtytxt(r.qty) || ' → ' || fn_qtytxt(nq),
    case when committed > 0 then 'จ่าย/ยืมไปแล้ว ' || fn_qtytxt(committed) end, case when synced then 'แก้จำนวนในใบเบิกตามด้วย' end));
  return jsonb_build_object('ok', true, 'changed', 1, 'was', r.qty, 'qty', nq, 'reqSynced', synced, 'remain', nq - committed);
end $$;
grant execute on function rpc_edit_receipt_qty(jsonb) to anon;
