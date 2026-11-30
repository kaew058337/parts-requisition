-- แก้ไขใบส่งคืนย้อนหลัง (ทั้งใบ ตามที่หนังสือ) รวมแก้ S/N รายแถว
create or replace function public.rpc_edit_return(p jsonb) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare doc text := btrim(coalesce(p->>'docNo','')); rw jsonb; r returns_out; n int := 0; ch text[] := '{}'; so text; si text; nd date;
  part_ text := btrim(coalesce(p->>'part','')); name_ text := btrim(coalesce(p->>'name',''));
begin
  perform fn_lock();
  if doc = '' then raise exception 'ไม่พบที่หนังสือ'; end if;
  if not exists (select 1 from returns_out where letter_no = doc) then raise exception 'ไม่พบใบส่งคืน %', doc; end if;
  if exists (select 1 from returns_out where letter_no = doc and note like '[นำเข้าจากไฟล์เดิม]%') then raise exception 'ใบที่นำเข้าจากไฟล์เดิมแก้ไขไม่ได้'; end if;
  if part_ = '' and name_ = '' then raise exception 'กรุณากรอก Part number หรือชื่อพัสดุ'; end if;
  nd := fn_date(p->>'date');
  update returns_out set part_no = part_, name = name_, machine = btrim(coalesce(p->>'machine','')), issue_text = btrim(coalesce(p->>'issue','')),
    condition = btrim(coalesce(p->>'condition','')), sender = btrim(coalesce(p->>'sender','')), receiver = btrim(coalesce(p->>'receiver','')),
    card_no = btrim(coalesce(p->>'cardNo','')),
    recorded_at = case when nd is null then recorded_at else ((nd + (recorded_at at time zone 'Asia/Bangkok')::time)::timestamp) at time zone 'Asia/Bangkok' end
  where letter_no = doc;
  get diagnostics n = row_count;
  for rw in select * from jsonb_array_elements(coalesce(p->'rows','[]')) loop
    select * into r from returns_out where seq = nullif(rw->>'seq','')::bigint and letter_no = doc;
    if not found then continue; end if;
    so := btrim(coalesce(rw->>'serialOut', r.serial_out)); si := btrim(coalesce(rw->>'serialIn', r.serial_in));
    if so <> r.serial_out and so <> '' and exists (select 1 from returns_out x where x.letter_no = doc and x.seq <> r.seq and upper(x.serial_out) = upper(so)) then raise exception 'Serial ซ้ำกันในใบเดียวกัน: %', so; end if;
    update returns_out set serial_out = so, serial_in = si,
      qty = case when so <> '' then 1 when nullif(btrim(coalesce(rw->>'qty','')),'') is not null then fn_num(rw->>'qty') else qty end
    where seq = r.seq;
  end loop;
  perform fn_log(p->>'by', 'แก้ไขใบส่งคืน', '', concat_ws(' | ', doc, part_, name_, 'เครื่อง ' || btrim(coalesce(p->>'machine','')), nullif('การ์ด ' || btrim(coalesce(p->>'cardNo','')), 'การ์ด ')));
  return jsonb_build_object('ok', true, 'docNo', doc, 'rows', n);
end $$;
grant execute on function public.rpc_edit_return(jsonb) to anon;
