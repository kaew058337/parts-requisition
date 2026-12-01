-- 027: แก้ไขรายการจ่ายย้อนหลัง (วันที่จ่าย / TAIL(เครื่อง) / ช่างผู้รับ / หมายเหตุ) — ไม่แก้จำนวน/ล็อต (ต้องยกเลิกแล้วจ่ายใหม่)
create or replace function rpc_edit_issue(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare i issues; nd date := fn_date(p->>'date'); nt text := btrim(coalesce(p->>'tail','')); nc text := btrim(coalesce(p->>'tech','')); nn text := btrim(coalesce(p->>'note',''));
        diffs text[] := '{}'; pd_n int := 0;
begin
  perform fn_lock();
  select * into i from issues where seq = nullif(p->>'seq','')::bigint;
  if not found then raise exception 'ไม่พบรายการจ่าย (อาจถูกยกเลิกไปแล้ว)'; end if;
  if i.doc_no = 'ประวัติเดิม' then raise exception 'รายการนำเข้าจากประวัติเดิม แก้ไขไม่ได้'; end if;
  if i.technician = '' and i.doc_no <> 'จ่ายตรง' then raise exception 'รายการนี้เป็นการโอนเข้าใบเบิก ไม่ใช่การจ่ายให้ช่าง'; end if;
  if nd is null then nd := i.issue_date; end if;
  if nc = '' then raise exception 'กรุณากรอกชื่อช่างที่รับพัสดุ'; end if;
  if nd > fn_today() then raise exception 'วันที่จ่ายเป็นวันในอนาคตไม่ได้'; end if;
  if nd <> i.issue_date then diffs := diffs || ('วันที่: ' || i.issue_date || ' → ' || nd); end if;
  if nt <> i.tail_no then diffs := diffs || ('TAIL: ' || i.tail_no || ' → ' || nt); end if;
  if nc <> i.technician then diffs := diffs || ('ช่าง: ' || i.technician || ' → ' || nc); end if;
  if nn <> i.note then diffs := diffs || ('หมายเหตุ: ' || i.note || ' → ' || nn); end if;
  if array_length(diffs,1) is null then return jsonb_build_object('ok', true, 'changed', 0); end if;
  update issues set issue_date = nd, tail_no = nt, technician = nc, note = nn where seq = i.seq;
  if nd <> i.issue_date and i.doc_no not in ('จ่ายตรง','') then
    update requisitions set pay_date = nd where doc_no = i.doc_no and part_no = i.part_no and pay_date = i.issue_date;
    get diagnostics pd_n = row_count;
  end if;
  perform fn_log(p->>'by', 'แก้การจ่าย', i.doc_no, concat_ws(' | ', i.part_no, i.name, 'ลำดับจ่าย ' || i.seq, array_to_string(diffs, ' | ')));
  return jsonb_build_object('ok', true, 'changed', array_length(diffs,1), 'payDate', pd_n);
end $$;
grant execute on function rpc_edit_issue(jsonb) to anon;
