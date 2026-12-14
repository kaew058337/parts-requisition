-- 037: ข้อความรายงานสัปดาห์ทางไลน์ แบบใหม่ (ตามที่ผู้ใช้สั่ง 14 ธ.ค.)
-- 1 หัวรายงานช่วงวันที่ · 2 TCI: ค้างรับ + รับแล้วรอติดตั้ง (P/N ชื่อ เลขใบเบิก) · 3 TAI เกินกำหนดส่ง (เลขใบเบิก + จำนวนวันที่เกิน)
-- 4 ติดตั้งสัปดาห์หน้า · 5 รับ/เบิก/จ่ายกี่รายการ.  ห้ามมีบรรทัดว่างซ้อน (Edge Function แยกข้อความด้วย \n\n เพื่อแทรกลิงก์รายงาน)
create or replace function fn_line_weekly_text(today date default fn_today()) returns text language plpgsql security definer set search_path = public as $$
declare
  w jsonb := rpc_get_weekly(jsonb_build_object('date', to_char(today, 'YYYY-MM-DD'))); s jsonb := w->'tciSum';
  d1 date := make_date(split_part(w->>'w1','/',3)::int - 543, split_part(w->>'w1','/',2)::int, split_part(w->>'w1','/',1)::int);
  d2 date := make_date(split_part(w->>'w2','/',3)::int - 543, split_part(w->>'w2','/',2)::int, split_part(w->>'w2','/',1)::int);
  mn text[] := array['ม.ค.','ก.พ.','มี.ค.','เม.ย.','พ.ค.','มิ.ย.','ก.ค.','ส.ค.','ก.ย.','ต.ค.','พ.ย.','ธ.ค.'];
  L text[] := '{}'; x record; n int; miss int; rng text; lim int := 8;
begin
  rng := case when extract(month from d1) = extract(month from d2)
    then extract(day from d1)::int || ' – ' || extract(day from d2)::int || ' ' || mn[extract(month from d2)::int] || ' ' || ((extract(year from d2)::int + 543) % 100)
    else extract(day from d1)::int || ' ' || mn[extract(month from d1)::int] || ' – ' || extract(day from d2)::int || ' ' || mn[extract(month from d2)::int] || ' ' || ((extract(year from d2)::int + 543) % 100) end;
  L := L || ('📄 รายงานสรุปประจำสัปดาห์ ' || rng) || '────────────'::text;

  -- 2) TCI
  L := L || ('📊 TCI เดือนนี้: รับแล้ว ' || coalesce(s->>'done','0') || '/' || coalesce(s->>'total','0'));
  select count(*) into n from v_req_status v where v.item_type in ('LRU(TCI)','SP(TCI)') and v.remain > 0;
  if n > 0 then
    L := L || ('⏳ ค้างรับ ' || n || ' รายการ');
    for x in select v.* from v_req_status v where v.item_type in ('LRU(TCI)','SP(TCI)') and v.remain > 0 order by v.install nulls last, v.doc_no limit lim loop
      L := L || ('   • ' || coalesce(nullif(x.part_no,''),'-') || ' ' || x.name || ' · ใบเบิก ' || x.doc_no || case when x.install is not null then ' · ติดตั้ง ' || fn_ld(x.install) else '' end);
    end loop;
    if n > lim then L := L || ('   …และอีก ' || (n - lim) || ' รายการ (ดูในรายงานฉบับเต็ม)'); end if;
  end if;
  select count(*) into n from v_req_status v where v.item_type in ('LRU(TCI)','SP(TCI)') and v.remain <= 0 and v.install is not null and v.install >= today;
  if n > 0 then
    L := L || ('✅ รับแล้ว รอติดตั้ง ' || n || ' รายการ');
    for x in select v.* from v_req_status v where v.item_type in ('LRU(TCI)','SP(TCI)') and v.remain <= 0 and v.install is not null and v.install >= today order by v.install, v.doc_no limit lim loop
      L := L || ('   • ' || coalesce(nullif(x.part_no,''),'-') || ' ' || x.name || ' · ใบเบิก ' || x.doc_no || ' · ติดตั้ง ' || fn_ld(x.install));
    end loop;
    if n > lim then L := L || ('   …และอีก ' || (n - lim) || ' รายการ (ดูในรายงานฉบับเต็ม)'); end if;
  end if;

  -- 3) TAI เกินกำหนดส่ง
  select count(*) into n from jsonb_array_elements(w->'tai') e where (e->>'label') ~ '^เลยกำหนดส่ง [0-9]+ วัน';
  L := L || ('🚚 พัสดุค้างจ่าย (TAI) เกินกำหนดส่ง ' || n || ' จากทั้งหมด ' || jsonb_array_length(w->'tai') || ' รายการ');
  if n > 0 then
    for x in select e->>'doc' doc, substring(e->>'label' from '^เลยกำหนดส่ง ([0-9]+) วัน')::int days from jsonb_array_elements(w->'tai') e
             where (e->>'label') ~ '^เลยกำหนดส่ง [0-9]+ วัน' order by 2 desc, 1 limit 10 loop
      L := L || ('   • ' || x.doc || ' · เกิน ' || x.days || ' วัน');
    end loop;
    if n > 10 then L := L || ('   …และอีก ' || (n - 10) || ' รายการ (ดูในรายงานฉบับเต็ม)'); end if;
  end if;

  -- 4) ติดตั้งสัปดาห์หน้า
  select count(*) into miss from jsonb_array_elements(w->'next') e where (e->>'remain')::numeric > 0;
  L := L || ('🔧 ติดตั้งสัปดาห์หน้า ' || jsonb_array_length(w->'next') || ' รายการ' || case when jsonb_array_length(w->'next') > 0 then case when miss > 0 then ' · ของยังไม่มา ' || miss else ' · ของมาครบ' end else '' end);

  -- 5) ความเคลื่อนไหว
  L := L || ('📦 สัปดาห์นี้ รับ ' || jsonb_array_length(w->'recv') || ' รายการ · เบิก ' || jsonb_array_length(w->'reqs') || ' รายการ · จ่าย ' || jsonb_array_length(w->'iss') || ' รายการ');
  return array_to_string(L, E'\n');
end $$;
