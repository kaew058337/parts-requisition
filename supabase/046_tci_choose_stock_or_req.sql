-- 046: TCI เลือกได้ว่าชิ้นไหนใช้ของคลัง ชิ้นไหนเบิก (แบ่งจำนวนได้) + แสดงรายการยังไม่ได้เบิกในหน้างาน TCI + เปลี่ยนใจกลับไปรอเบิก
--  แบ่งจำนวน: แถวเดิมใน tci_inbox เหลือ "รอเบิก" ส่วนที่แบ่งไปเป็นแถวใหม่ (เบิกแล้ว / ใช้ของคลัง)
create or replace function rpc_tci_inbox_use_stock(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare t record; q numeric; qs jsonb := coalesce(p->'qtys','{}'::jsonb); n int := 0;
begin
  perform fn_lock();
  for t in select * from tci_inbox where status = 'รอเบิก' and id in (select (e)::bigint from jsonb_array_elements_text(coalesce(p->'ids','[]'::jsonb)) e) order by id loop
    q := t.qty;
    if nullif(qs->>(t.id::text), '') is not null then q := (qs->>(t.id::text))::numeric; end if;
    if q is null or q <= 0 or q > t.qty then raise exception 'จำนวนของ % ต้องอยู่ระหว่าง 1 ถึง %', t.part_no, t.qty; end if;
    if q < t.qty then
      update tci_inbox set qty = t.qty - q where id = t.id;
      insert into tci_inbox(part_no, name, qty, machine, install, serial_no, item_type, issue_text, src_file, status, done_at)
      values (t.part_no, t.name, q, t.machine, t.install, t.serial_no, t.item_type, t.issue_text, t.src_file, 'ใช้ของคลัง', now());
    else
      update tci_inbox set status = 'ใช้ของคลัง', done_at = now() where id = t.id;
    end if;
    perform fn_log(p->>'by', 'นำเข้า', '', 'TCI ใช้ของในคลัง ' || t.part_no || ' เครื่อง ' || t.machine || ' จำนวน ' || q);
    n := n + 1;
  end loop;
  return jsonb_build_object('used', n);
end $$;

-- เปลี่ยนใจ: รายการที่ใช้ของคลัง กลับไปรอเบิก
create or replace function rpc_tci_inbox_return(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare t record;
begin
  perform fn_lock();
  select * into t from tci_inbox where id = (p->>'id')::bigint and status = 'ใช้ของคลัง';
  if not found then raise exception 'ไม่พบรายการ (อาจถูกเปลี่ยนไปแล้ว)'; end if;
  update tci_inbox set status = 'รอเบิก', done_at = null where id = t.id;
  perform fn_log(p->>'by', 'นำเข้า', '', 'TCI กลับไปรอเบิก ' || t.part_no || ' เครื่อง ' || t.machine || ' จำนวน ' || t.qty);
  return jsonb_build_object('ok', true);
end $$;

create or replace function rpc_tci_inbox_issue(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare tk text := nullif(btrim(coalesce(p->>'token','')),''); res jsonb; t record; r jsonb; docs jsonb := '[]'::jsonb; q numeric; qs jsonb := coalesce(p->'qtys','{}'::jsonb);
begin
  perform fn_lock();
  if tk is not null then select result into res from idempotency where token = tk; if found then return res; end if; end if;
  if btrim(coalesce(p->>'fullName','')) = '' then raise exception 'กรุณาเลือกผู้เบิก'; end if;
  for t in select * from tci_inbox where status = 'รอเบิก' and id in (select (e)::bigint from jsonb_array_elements_text(coalesce(p->'ids','[]'::jsonb)) e) order by install, machine, id loop
    q := t.qty;
    if nullif(qs->>(t.id::text), '') is not null then q := (qs->>(t.id::text))::numeric; end if;
    if q is null or q <= 0 then raise exception 'จำนวนของ % ต้องมากกว่า 0 (ถ้าไม่ต้องเบิกให้ติ๊กออกหรือกดลบ)', t.part_no; end if;
    if q > t.qty then raise exception 'จำนวนของ % เกินจำนวนในตาราง TCI (% )', t.part_no, t.qty; end if;
    r := fn_requisition_core(jsonb_build_object('date', p->>'date', 'urgency', coalesce(p->>'urgency','เบิกธรรมดา'), 'machine', t.machine,
        'issue', concat_ws(' · ', nullif(t.issue_text,'')), 'rank', coalesce(p->>'rank',''), 'fullName', p->>'fullName', 'position', coalesce(p->>'position',''), 'by', p->>'by',
        'requireInstall', true,
        'items', jsonb_build_array(jsonb_build_object('part', t.part_no, 'name', t.name, 'qty', q, 'unit', 'EA', 'itemType', t.item_type, 'install', to_char(t.install, 'YYYY-MM-DD')))));
    if q < t.qty then
      update tci_inbox set qty = t.qty - q where id = t.id;   -- ส่วนที่เหลือยังรอเบิก (เลือกเบิกหรือใช้ของคลังต่อได้)
      insert into tci_inbox(part_no, name, qty, machine, install, serial_no, item_type, issue_text, src_file, status, doc_no, done_at)
      values (t.part_no, t.name, q, t.machine, t.install, t.serial_no, t.item_type, t.issue_text, t.src_file, 'เบิกแล้ว', r->>'docNo', now());
    else
      update tci_inbox set status = 'เบิกแล้ว', doc_no = r->>'docNo', done_at = now() where id = t.id;
    end if;
    docs := docs || jsonb_build_object('docNo', r->>'docNo', 'part', t.part_no, 'name', t.name, 'qty', q, 'unit', 'EA', 'itemType', t.item_type,
                      'machine', t.machine, 'issue', t.issue_text);
  end loop;
  if jsonb_array_length(docs) = 0 then raise exception 'ไม่พบรายการที่เลือก (อาจถูกเบิกหรือลบไปแล้ว)'; end if;
  res := jsonb_build_object('docNo', docs->0->>'docNo', 'docs', docs, 'count', jsonb_array_length(docs));
  if tk is not null then insert into idempotency(token, result) values (tk, res) on conflict do nothing; end if;
  return res;
end $$;

-- รายการตาราง TCI ของเดือน: ใช้ของคลัง + ยังไม่ได้เบิก (wait=true) พร้อมยอดคงคลัง
create or replace function rpc_get_tci_stock_use(p jsonb default '{}'::jsonb) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'docNo', '', 'part', t.part_no, 'name', t.name, 'type', t.item_type, 'qty', t.qty,
      'got', case when t.status = 'รอเบิก' then 0 else t.qty end, 'remain', 0, 'unit', 'EA', 'reqDate', '', 'install', fn_thai(t.install), 'daysLeft', t.install - fn_today(),
      'instLate', false, 'status', case when t.status = 'รอเบิก' then 'ยังไม่ได้เบิก' else 'มีของในคลัง · รอติดตั้ง' end, 'urgency', '', 'machine', t.machine,
      'late', false, 'tai', null, 'noReq', true, 'wait', t.status = 'รอเบิก', 'sn', t.serial_no, 'issue', t.issue_text,
      'stock', coalesce((select sum(l.remain) from v_lots l where l.remain > 0 and fn_srch_n(l.part_no) = fn_srch_n(t.part_no)), 0)) order by t.install, t.machine, t.id), '[]'::jsonb)
  from tci_inbox t
  where t.status in ('ใช้ของคลัง', 'รอเบิก') and to_char(t.install, 'YYYY-MM') = case when coalesce(p->>'month','') ~ '^\d{4}-\d{2}$' then p->>'month' else to_char(fn_today(), 'YYYY-MM') end
$$;

-- ส่งไฟล์ TCI ซ้ำ: นับรวมจำนวนทุกส่วนที่แบ่งไว้ (รอเบิก + ใช้ของคลัง + เบิกแล้วที่ใบเบิกยังไม่ยกเลิก)
create or replace function fn_tci_ingest(items jsonb, src text default '') returns jsonb language plpgsql volatile security definer set search_path = public as $$
declare x jsonb; added int := 0; dup int := 0; d date;
begin
  perform fn_lock();
  for x in select e from jsonb_array_elements(coalesce(items, '[]'::jsonb)) e loop
    d := fn_date(x->>'install');
    if d is null or coalesce(fn_num(x->>'qty'), 0) <= 0 or btrim(coalesce(x->>'part','')) = '' then continue; end if;
    if coalesce((select sum(t.qty) from tci_inbox t where t.part_no = x->>'part' and t.machine = x->>'machine' and t.install = d and t.serial_no = coalesce(x->>'sn','')
                  and (t.status in ('รอเบิก', 'ใช้ของคลัง') or (t.status = 'เบิกแล้ว' and exists (select 1 from requisitions r where r.doc_no = t.doc_no and r.part_no = t.part_no and not r.cancelled)))), 0) >= fn_num(x->>'qty')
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
grant execute on function rpc_tci_inbox_use_stock(jsonb), rpc_tci_inbox_return(jsonb), rpc_tci_inbox_issue(jsonb), rpc_get_tci_stock_use(jsonb) to anon, authenticated, service_role;
