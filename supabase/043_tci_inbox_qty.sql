-- 043: รายการ TCI รอเบิก — ปรับจำนวนก่อนออกใบเบิกได้ (น้อยกว่าที่ไลน์อ่านมา) + แสดงของคงคลังของ P/N นั้น
-- p.qtys = { "<id>": จำนวน } ถ้าไม่ส่ง/ไม่มี id ใช้จำนวนเดิม ; ต้อง > 0 และไม่เกินจำนวนเดิม
create or replace function rpc_get_tci_inbox() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'part', t.part_no, 'name', t.name, 'qty', t.qty, 'machine', t.machine, 'install', to_char(t.install, 'YYYY-MM-DD'),
      'installTh', fn_thai(t.install), 'sn', t.serial_no, 'itemType', t.item_type, 'issue', t.issue_text, 'src', t.src_file,
      'stock', coalesce((select sum(l.remain) from v_lots l where l.remain > 0 and fn_srch_n(l.part_no) = fn_srch_n(t.part_no)), 0)) order by t.install, t.machine, t.id), '[]'::jsonb)
  from tci_inbox t where t.status = 'รอเบิก'
$$;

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
    update tci_inbox set status = 'เบิกแล้ว', doc_no = r->>'docNo', done_at = now() where id = t.id;
    if q < t.qty then perform fn_log(p->>'by', 'นำเข้า', r->>'docNo', 'TCI ' || t.part_no || ' เครื่อง ' || t.machine || ': ตารางต้องการ ' || t.qty || ' เบิก ' || q || ' (ส่วนที่เหลือใช้ของในคลัง)'); end if;
    docs := docs || jsonb_build_object('docNo', r->>'docNo', 'part', t.part_no, 'name', t.name, 'qty', q, 'unit', 'EA', 'itemType', t.item_type,
                      'machine', t.machine, 'issue', t.issue_text);
  end loop;
  if jsonb_array_length(docs) = 0 then raise exception 'ไม่พบรายการที่เลือก (อาจถูกเบิกหรือลบไปแล้ว)'; end if;
  res := jsonb_build_object('docNo', docs->0->>'docNo', 'docs', docs, 'count', jsonb_array_length(docs));
  if tk is not null then insert into idempotency(token, result) values (tk, res) on conflict do nothing; end if;
  return res;
end $$;
