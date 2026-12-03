-- 031: พัสดุคอนซูม (สิ้นเปลือง) — ไม่นับวันรอ/เกินกำหนด ตามสัญญา TAI-ทอ.
--  * กลุ่มพัสดุเพิ่มค่า 'คอนซูม' (สารเคมีถือเป็นคอนซูมด้วย)
--  * P/N ใดที่มีล็อตกลุ่ม สารเคมี/คอนซูม => fn_due_p ให้ due = null => ไม่มีวันครบกำหนด/วันเกิน/ไม่ขึ้นเกินกำหนด/ไม่นับ OTD
--  * คำนวณสดจากกลุ่มของ P/N: ตั้งกลุ่มแล้วมีผลกับใบเบิกเก่าของ P/N นั้นด้วย
alter table receipts drop constraint if exists receipts_item_group_check;
alter table receipts add constraint receipts_item_group_check check (item_group in ('', 'สารเคมี', 'คอนซูม'));

create or replace function fn_is_consumable(p_part text) returns boolean language sql stable as $$
  select coalesce(btrim(p_part),'') <> '' and exists (select 1 from receipts where part_no = p_part and item_group in ('สารเคมี','คอนซูม'))
$$;
create or replace function fn_due_p(d date, urg text, p_part text) returns date language sql stable as $$
  select case when fn_is_consumable(p_part) then null else fn_due(d, urg) end
$$;

do $$
declare f text; d text; v text; names text[] := array['fn_receive_core(jsonb)','rpc_get_dashboard(text)','rpc_get_pending_receive()','rpc_link_direct_issue(jsonb)'];
begin
  foreach f in array names loop
    d := pg_get_functiondef(f::regprocedure);
    d := regexp_replace(d, 'fn_due\((\w+)\.req_date, \1\.urgency\)', 'fn_due_p(\1.req_date, \1.urgency, \1.part_no)', 'g');
    execute d;
  end loop;
  -- ตัวตรวจกลุ่มพัสดุ ให้รับ 'คอนซูม'
  foreach f in array array['fn_receive_core(jsonb)','fn_resolve_grp(text,text,text)','rpc_edit_lot(jsonb)','rpc_save_doc_info(jsonb)'] loop
    d := pg_get_functiondef(f::regprocedure);
    d := replace(d, '<> ''สารเคมี''', 'not in (''สารเคมี'',''คอนซูม'')');
    execute d;
  end loop;
  -- aging ไม่นับคอนซูม (ไม่มี due)
  d := pg_get_functiondef('rpc_get_kpi(jsonb)'::regprocedure);
  d := replace(d, 'count(*) filter (where t - req_date <= 30)', 'count(*) filter (where due is not null and t - req_date <= 30)');
  d := replace(d, 'count(*) filter (where t - req_date > 30 and', 'count(*) filter (where due is not null and t - req_date > 30 and');
  d := replace(d, 'count(*) filter (where t - req_date > 60 and', 'count(*) filter (where due is not null and t - req_date > 60 and');
  d := replace(d, 'count(*) filter (where t - req_date > 90)', 'count(*) filter (where due is not null and t - req_date > 90)');
  execute d;
  -- views
  foreach v in array array['v_req_status','v_kpi_lines'] loop
    d := pg_get_viewdef(v::regclass);
    d := regexp_replace(d, 'fn_due\((\w+)\.req_date, \1\.urgency\)', 'fn_due_p(\1.req_date, \1.urgency, \1.part_no)', 'g');
    execute 'create or replace view ' || v || ' with (security_invoker = true) as ' || d;
  end loop;
end $$;
