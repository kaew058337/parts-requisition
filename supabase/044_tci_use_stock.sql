-- 044: ปุ่ม "ใช้ของในคลัง (ไม่เบิก)" ในรายการ TCI รอเบิก → รายการยังแสดงในหน้า "งาน TCI" เป็น "รับแล้ว · รอติดตั้ง"
--  tci_inbox.status = 'ใช้ของคลัง' ; ส่งไฟล์ TCI ซ้ำจะไม่สร้างรายการใหม่ (นับเป็นซ้ำ)
create or replace function rpc_tci_inbox_use_stock(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  perform fn_lock();
  update tci_inbox set status = 'ใช้ของคลัง', done_at = now()
   where status = 'รอเบิก' and id in (select (e)::bigint from jsonb_array_elements_text(coalesce(p->'ids','[]'::jsonb)) e);
  get diagnostics n = row_count;
  perform fn_log(p->>'by', 'นำเข้า', '', 'TCI ใช้ของในคลัง (ไม่เบิก) ' || n || ' รายการ');
  return jsonb_build_object('used', n);
end $$;

-- รายการ TCI ของเดือน ym (YYYY-MM) ที่ใช้ของในคลังแทนการเบิก — รูปแบบเดียวกับแถว tci ของแดชบอร์ด
create or replace function rpc_get_tci_stock_use(p jsonb default '{}'::jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'docNo', '', 'part', t.part_no, 'name', t.name, 'type', t.item_type, 'qty', t.qty, 'got', t.qty, 'remain', 0, 'unit', 'EA',
      'reqDate', '', 'install', fn_thai(t.install), 'daysLeft', t.install - fn_today(), 'instLate', false, 'status', 'มีของในคลัง · รอติดตั้ง', 'urgency', '', 'machine', t.machine,
      'late', false, 'tai', null, 'noReq', true, 'sn', t.serial_no, 'issue', t.issue_text) order by t.install, t.machine, t.id), '[]'::jsonb)
  from tci_inbox t
  where t.status = 'ใช้ของคลัง' and to_char(t.install, 'YYYY-MM') = case when coalesce(p->>'month','') ~ '^\d{4}-\d{2}$' then p->>'month' else to_char(fn_today(), 'YYYY-MM') end
$$;

create or replace function fn_tci_ingest(items jsonb, src text default '') returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare x jsonb; added int := 0; dup int := 0; d date;
begin
  perform fn_lock();
  for x in select e from jsonb_array_elements(coalesce(items, '[]'::jsonb)) e loop
    d := fn_date(x->>'install');
    if d is null or coalesce(fn_num(x->>'qty'), 0) <= 0 or btrim(coalesce(x->>'part','')) = '' then continue; end if;
    if exists (select 1 from tci_inbox t where t.status in ('รอเบิก', 'ใช้ของคลัง') and t.part_no = x->>'part' and t.machine = x->>'machine' and t.install = d and t.qty = fn_num(x->>'qty') and t.serial_no = coalesce(x->>'sn',''))
       or exists (select 1 from requisitions r where not r.cancelled and r.part_no = x->>'part' and r.machine = x->>'machine' and r.tci_install_date = d and r.qty = fn_num(x->>'qty'))
    then dup := dup + 1; continue; end if;
    insert into tci_inbox(part_no, name, qty, machine, install, serial_no, item_type, issue_text, src_file)
    values (x->>'part', coalesce(x->>'name',''), fn_num(x->>'qty'), x->>'machine', d, coalesce(x->>'sn',''),
            case when coalesce(x->>'sn','') <> '' then 'LRU(TCI)' else 'SP(TCI)' end, coalesce(x->>'issue',''), coalesce(src,''));
    added := added + 1;
  end loop;
  perform fn_log('ไลน์', 'นำเข้า', '', 'อ่านตาราง TCI จากไลน์ ' || added || ' รายการ (ซ้ำ ' || dup || ') ' || coalesce(src,''));
  return jsonb_build_object('added', added, 'dup', dup, 'pending', (select count(*) from tci_inbox where status = 'รอเบิก'));
end $$;
revoke all on function fn_tci_ingest(jsonb, text) from public, anon, authenticated;
grant execute on function fn_tci_ingest(jsonb, text) to service_role;
grant execute on function rpc_tci_inbox_use_stock(jsonb), rpc_get_tci_stock_use(jsonb) to anon, authenticated, service_role;
