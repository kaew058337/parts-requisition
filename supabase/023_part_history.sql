-- ประวัติตาม Part number: สรุป + ที่เก็บ + S/N + เส้นเวลา (รับ/จ่าย/ยืม/ส่งคืน/เคลม)
create or replace function public.rpc_get_part_history(p_part text) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare key text := upper(btrim(coalesce(p_part,''))); nm text := ''; typ text := '';
  rcv numeric := 0; iss numeric := 0; ret numeric := 0; onhand numeric := 0; lo numeric := 0; sns int := 0;
  evj jsonb; locj jsonb; lotj jsonb; alt jsonb;
begin
  if key = '' then raise exception 'กรุณากรอก Part number'; end if;
  create temp table if not exists _pe(t text, d date, o int, txt text, sn text, qty numeric, ref text, machine text, loc text) on commit drop;
  truncate _pe;
  insert into _pe select 'rcv', received_date, 1, case source when 'ใบเบิก' then 'รับตามใบเบิก ' || doc_no when 'ยอดยกมา' then 'ยอดยกมา' when 'รับก่อนเบิก' then 'รับก่อนเบิก' when 'รับจากเคลม' then 'รับกลับจากเคลม' else source end,
      serial_no, qty, doc_no, '', location from receipts where upper(part_no) = key;
  insert into _pe select case when technician <> '' then 'install' else 'out' end, issue_date, 2, case when technician <> '' then 'จ่ายให้ช่าง/ติดตั้ง' else 'จ่ายออก' end || case when technician <> '' then ' · ช่าง ' || technician else '' end,
      serial_no, qty, doc_no, tail_no, '' from issues where upper(part_no) = key and qty > 0;
  insert into _pe select 'install', issue_date, 2, 'จ่ายให้ช่าง/ติดตั้ง (ประวัติเดิม)', serial_no, qty, 'ประวัติเดิม', tail_no, '' from legacy_issues where upper(part_no) = key;
  insert into _pe select 'out', loan_date, 2, 'ยืมออก · ผู้ยืม ' || borrower, serial_no, qty, 'ยืม #' || seq, '', '' from loans where upper(part_no) = key;
  insert into _pe select 'remove', (recorded_at at time zone 'Asia/Bangkok')::date, 3, 'ส่งคืน/ถอดออก' || case when serial_in <> '' then ' (ใส่แทนด้วย ' || serial_in || ')' else '' end, serial_out, qty, letter_no, machine, '' from returns_out where upper(part_no) = key;
  insert into _pe select 'claim', sent_date, 4, 'ส่งเคลม #' || claim_no || case when vendor <> '' then ' → ' || vendor else '' end || case when status <> '' then ' · ' || status else '' end, serial_no, 1, letter_no, '', '' from claims where upper(part_no) = key;
  insert into _pe select 'alt', (created_at at time zone 'Asia/Bangkok')::date, 0, 'ใบเบิก ' || doc_no || ' เบิกเป็น P/N ' || orig_part_no || ' แต่ได้รับจริงเป็น ' || part_no, '', qty, doc_no, '', '' from requisitions where upper(part_no) = key and orig_part_no <> '';
  insert into _pe select 'alt', (created_at at time zone 'Asia/Bangkok')::date, 0, 'ใบเบิก ' || doc_no || ' เบิก P/N นี้ แต่ได้รับจริงเป็น ' || part_no, '', qty, doc_no, '', '' from requisitions where upper(orig_part_no) = key and orig_part_no <> '';
  if not exists (select 1 from _pe) then raise exception 'ไม่พบ Part number % ในระบบ', p_part; end if;
  select r.name, r.item_type into nm, typ from receipts r where upper(r.part_no) = key order by r.seq desc limit 1;
  if nm is null then select ro.name into nm from returns_out ro where upper(ro.part_no) = key limit 1; end if;
  if nm is null then select li.name into nm from legacy_issues li where upper(li.part_no) = key limit 1; end if;
  select coalesce(sum(qty),0) into rcv from receipts where upper(part_no) = key;
  select coalesce(sum(qty),0) into iss from issues where upper(part_no) = key and qty > 0;
  select coalesce(sum(qty),0) into ret from returns_out where upper(part_no) = key;
  select coalesce(sum(remain),0), coalesce(sum(loan_out),0), count(*) filter (where serial_no <> '') into onhand, lo, sns from v_lots where upper(part_no) = key and remain > 0;
  select coalesce(jsonb_agg(jsonb_build_object('loc', loc, 'qty', q) order by loc), '[]'::jsonb) into locj
    from (select coalesce(nullif(location,''),'(ไม่ระบุที่เก็บ)') loc, sum(remain) q from v_lots where upper(part_no) = key and remain > 0 group by 1) x;
  select coalesce(jsonb_agg(jsonb_build_object('seq', seq, 'sn', serial_no, 'qty', remain, 'loc', location, 'recv', fn_thai(received_date)) order by serial_no, seq), '[]'::jsonb) into lotj
    from (select * from v_lots where upper(part_no) = key and remain > 0 order by serial_no, seq limit 200) y;
  select coalesce(jsonb_agg(jsonb_build_object('t', t, 'date', fn_thai(d), 'text', txt, 'sn', sn, 'qty', qty, 'ref', ref, 'machine', machine, 'loc', loc) order by coalesce(d, date '0001-01-01') desc, o desc), '[]'::jsonb) into evj
    from (select * from _pe order by coalesce(d, date '0001-01-01') desc, o desc limit 300) z;
  return jsonb_build_object('part', btrim(p_part), 'name', coalesce(nm,''), 'type', coalesce(typ,''),
    'received', rcv, 'issued', iss, 'returned', ret, 'onHand', onhand, 'loanOut', lo, 'serials', sns,
    'locations', locj, 'lots', lotj, 'events', evj, 'eventCount', (select count(*) from _pe));
end $$;
grant execute on function public.rpc_get_part_history(text) to anon;
