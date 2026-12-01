-- 025: เปลี่ยนประเภทพัสดุ (LRU/SP/…(TCI)) ของใบเบิก แม้จ่ายไปแล้ว -> แก้ requisitions + receipts ให้ตรงกัน (รายงานสิ้นเปลืองอ่านจาก receipts)
create or replace function rpc_set_doc_type(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare d text := fn_docno(p->>'docNo'); nt text := btrim(coalesce(p->>'type','')); r requisitions; n1 int; n2 int; olds text;
begin
  perform fn_lock();
  if nt = 'สารเคมี' then nt := 'SP'; end if;
  if nt not in ('LRU','SP','LRU(TCI)','SP(TCI)') then raise exception 'ประเภทพัสดุไม่ถูกต้อง'; end if;
  select * into r from requisitions where doc_no = d order by seq limit 1;
  if not found then raise exception 'ไม่พบใบเบิกเลขที่ %', p->>'docNo'; end if;
  if r.cancelled then raise exception 'ใบเบิกนี้ถูกยกเลิกแล้ว'; end if;
  select string_agg(distinct item_type, ',') into olds from requisitions where doc_no = d;
  update requisitions set item_type = nt where doc_no = d and item_type <> nt;
  get diagnostics n1 = row_count;
  update receipts set item_type = nt where doc_no = d and source in ('ใบเบิก','รับก่อนเบิก') and item_type <> nt;
  get diagnostics n2 = row_count;
  perform fn_log(p->>'by', 'เปลี่ยนประเภทพัสดุ', d, concat_ws(' | ', r.part_no, r.name, olds || ' → ' || nt, 'ใบเบิก ' || n1 || ' แถว, รับ ' || n2 || ' แถว'));
  return jsonb_build_object('ok', true, 'req', n1, 'rcv', n2, 'type', nt);
end $$;
grant execute on function rpc_set_doc_type(jsonb) to anon;
