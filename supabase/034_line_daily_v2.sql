-- 034: รายงานประจำวันทางไลน์ — จัดรูปแบบใหม่ให้หัวหน้าอ่านง่าย + เพิ่ม "พัสดุที่รับวันนี้" + แสดง "ข้อขัดข้อง" ของใบเบิก
-- mode: 'urgent' (แจ้งด่วน 1-2), 'daily' (ส่งทุกวัน 16:10 = 1+2+3), 'full' (ทดสอบ = 1+2+3+4)
create or replace function fn_line_clip(t text, n int) returns text language sql immutable as $$
  select case when length(btrim(coalesce(t,''))) > n then left(btrim(t), n) || '…' else btrim(coalesce(t,'')) end $$;

create or replace function fn_line_digest2(today date, mode text) returns text language plpgsql security definer set search_path = public as $$
declare
  tomorrow date := today + 1; target date := fn_next_workday(today); L text[] := '{}'; x record; n int; multi boolean;
  ym text := to_char(today, 'YYYY-MM'); dash jsonb; s jsonb; lim int := 8; sep text := E'━━━━━━━━━━━━━━'; body text; iss text;
begin
  -- 1) TCI
  select count(*) into n from v_req_status v where v.item_type in ('LRU(TCI)','SP(TCI)') and v.install between tomorrow and target and not (mode = 'urgent' and v.remain <= 0);
  if n > 0 then
    multi := tomorrow <> target;
    L := L || ('🔧 งาน TCI ที่จะติดตั้ง ' || case when multi then 'ภายใน' || fn_ldd(target) when target = tomorrow then 'พรุ่งนี้ (' || fn_ld(target) || ')' else fn_ldd(target) end || ' · ' || n || ' รายการ');
    for x in select v.*, coalesce(q.issue_text,'') issue, case when v.remain > 0 then fn_tai_obj(q, v.install) end tai
             from v_req_status v join requisitions q on q.seq = v.seq
             where v.item_type in ('LRU(TCI)','SP(TCI)') and v.install between tomorrow and target and not (mode = 'urgent' and v.remain <= 0)
             order by v.install, v.remain limit lim loop
      L := L || ((case when x.remain > 0 then '❌ ของยังไม่มา' else '✅ ของมาแล้ว' end) || ' · ' || coalesce(nullif(x.part_no,''), '-') || ' ' || x.name);
      L := L || ('    ใบเบิก ' || x.doc_no || case when x.machine <> '' then ' · เครื่อง ' || x.machine else '' end
        || case when multi then ' · ติดตั้ง ' || fn_ld(x.install) else '' end || case when x.remain > 0 then ' · ค้าง ' || x.remain else '' end);
      if btrim(x.issue) <> '' then L := L || ('    ข้อขัดข้อง: ' || fn_line_clip(x.issue, 60)); end if;
      if coalesce(x.tai->>'label','') <> '' then L := L || ('    TAI: ' || (x.tai->>'label')); end if;
    end loop;
    if n > lim then L := L || ('…และอีก ' || (n - lim) || ' รายการ (ดูในแอป)'); end if;
    L := array_append(L, '');
  end if;
  -- 2) AOG
  select count(*) into n from v_req_status v where v.urgency = 'AOG' and v.pay_date is null and v.remain > 0;
  if n > 0 then
    L := L || ('🚨 ใบเบิก AOG ค้างรับ · ' || n || ' รายการ');
    for x in select v.*, coalesce(q.issue_text,'') issue, fn_tai_obj(q, null) tai from v_req_status v join requisitions q on q.seq = v.seq
             where v.urgency = 'AOG' and v.pay_date is null and v.remain > 0 order by v.due nulls last, v.seq limit lim loop
      L := L || ('▪ ' || coalesce(nullif(x.part_no,''),'-') || ' ' || x.name);
      L := L || ('    ใบเบิก ' || x.doc_no || case when x.machine <> '' then ' · เครื่อง ' || x.machine else '' end || ' · ค้าง ' || x.remain
        || case when x.due is null then '' when x.due < today then ' · เลยกำหนด ' || (today - x.due) || ' วัน' else ' · กำหนด ' || fn_ld(x.due) end);
      if btrim(x.issue) <> '' then L := L || ('    ข้อขัดข้อง: ' || fn_line_clip(x.issue, 60)); end if;
      if coalesce(x.tai->>'label','') <> '' then L := L || ('    TAI: ' || (x.tai->>'label')); end if;
    end loop;
    if n > lim then L := L || ('…และอีก ' || (n - lim) || ' รายการ (ดูในแอป)'); end if;
    L := array_append(L, '');
  end if;
  if mode = 'urgent' then
    if cardinality(L) = 0 then return ''; end if;
    body := rtrim(array_to_string(L, E'\n'), E'\n');
    return '⚠️ แจ้งด่วน ' || fn_ldd(today) || E'\n' || sep || E'\n' || body;
  end if;
  -- 3) รับวันนี้
  select count(*) into n from (select 1 from receipts r where r.doc_no <> '' and coalesce(nullif(r.source,''),'ใบเบิก') = 'ใบเบิก' and r.received_date = today group by r.doc_no, r.part_no) z;
  if n > 0 then
    L := L || ('📦 พัสดุที่รับวันนี้ (มีใบเบิก) · ' || n || ' รายการ');
    for x in select r.doc_no, r.part_no, coalesce(nullif(max(r.name),''), max(q.name), '') name, coalesce(max(q.machine),'') machine, coalesce(max(q.issue_text),'') issue, sum(r.qty) qty
             from receipts r left join requisitions q on q.doc_no = r.doc_no and q.part_no = r.part_no and not q.cancelled
             where r.doc_no <> '' and coalesce(nullif(r.source,''),'ใบเบิก') = 'ใบเบิก' and r.received_date = today group by r.doc_no, r.part_no order by r.doc_no, r.part_no limit lim loop
      L := L || ('✔ ' || coalesce(nullif(x.part_no,''),'-') || ' ' || x.name);
      L := L || ('    ใบเบิก ' || x.doc_no || case when x.machine <> '' then ' · เครื่อง ' || x.machine else '' end || ' · จำนวน ' || x.qty);
      if btrim(x.issue) <> '' then L := L || ('    ข้อขัดข้อง: ' || fn_line_clip(x.issue, 60)); end if;
    end loop;
    if n > lim then L := L || ('…และอีก ' || (n - lim) || ' รายการ (ดูในแอป)'); end if;
    L := array_append(L, '');
  end if;
  -- 4) สถานะ TCI เดือนนี้ (เฉพาะ full)
  if mode = 'full' then
    dash := rpc_get_dashboard(ym); s := dash->'tciSum';
    if (s->>'total')::int > 0 then
      L := L || ('📊 สถานะงาน TCI เดือน ' || (array['ม.ค.','ก.พ.','มี.ค.','เม.ย.','พ.ค.','มิ.ย.','ก.ค.','ส.ค.','ก.ย.','ต.ค.','พ.ย.','ธ.ค.'])[extract(month from today)::int] || ' ' || ((extract(year from today)::int + 543) % 100));
      L := L || ('    รับแล้ว ' || (s->>'done') || '/' || (s->>'total') || case when (s->>'partial')::int > 0 then ' · รับบางส่วน ' || (s->>'partial') else '' end
        || case when (s->>'pending')::int > 0 then ' · ค้างรับ ' || (s->>'pending') else '' end || case when (s->>'overdue')::int > 0 then ' · เกินวันติดตั้ง ' || (s->>'overdue') else '' end);
      for x in select e from jsonb_array_elements(dash->'tci') e where (e->>'late')::boolean limit lim loop
        L := L || ('⚠️ ' || coalesce(nullif(x.e->>'part',''), x.e->>'name') || ' ' || (x.e->>'name'));
        L := L || ('    ใบเบิก ' || (x.e->>'docNo') || case when (x.e->>'instLate')::boolean then ' · เกินวันติดตั้ง ' || (-(x.e->>'daysLeft')::int) || ' วัน' else ' · เลยกำหนด' end || ' · ค้าง ' || (x.e->>'remain'));
      end loop;
      select count(*) into n from jsonb_array_elements(dash->'tci') e where (e->>'late')::boolean;
      if n > lim then L := L || ('…และอีก ' || (n - lim) || ' รายการ (ดูในแอป)'); end if;
      L := array_append(L, '');
    end if;
  end if;
  if cardinality(L) = 0 then return ''; end if;
  body := rtrim(array_to_string(L, E'\n'), E'\n');
  if length(body) > 4800 then body := left(body, 4800); body := regexp_replace(body, E'\n[^\n]*$', '') || E'\n…(ตัดข้อความ ดูต่อในแอป)'; end if;
  return '📋 สรุปประจำวัน ' || fn_ldd(today) || E'\n' || sep || E'\n' || body;
end $$;

-- ของเดิมเรียกผ่านฟังก์ชันนี้ (ใช้โดยปุ่มทดสอบ/แจ้งด่วน) — ส่งต่อให้เวอร์ชันใหม่
create or replace function fn_line_digest(today date, urgent_only boolean) returns text language sql security definer set search_path = public as $$
  select fn_line_digest2(today, case when urgent_only then 'urgent' else 'full' end) $$;

create or replace function fn_line_daily2(today date default fn_today()) returns jsonb language plpgsql security definer set search_path = public as $$
declare wk boolean; body text;
begin
  if not fn_is_workday(today) then return jsonb_build_object('text', '', 'weekly', false); end if;
  wk := fn_last_workday_of_week(today);
  body := fn_line_digest2(today, 'daily');
  if wk then return jsonb_build_object('text', fn_line_weekly_text(today) || case when body <> '' then E'\n\n' || body else '' end, 'weekly', true); end if;
  return jsonb_build_object('text', body, 'weekly', false);
end $$;
revoke all on function fn_line_clip(text,int), fn_line_digest2(date,text) from public, anon, authenticated;
