-- รับพัสดุ: P/N / ชื่อ ที่ได้รับจริงต่างจากใบเบิก (เก็บค่าเดิมไว้) + ปิดใบเบิกที่ TAI ส่งไม่ครบ
alter table requisitions add column if not exists orig_part_no text not null default '';
alter table requisitions add column if not exists orig_name text not null default '';
alter table requisitions add column if not exists orig_qty numeric;
alter table requisitions add column if not exists close_note text not null default '';

do $$ declare d text; blk text; begin
  select pg_get_functiondef('public.fn_receive_core(jsonb)'::regprocedure) into d;
  blk := $b$
  if v_qty <= 0 then raise exception 'กรุณากรอกจำนวนที่รับ'; end if;
  if (btrim(coalesce(p->>'actualPart','')) <> '' and upper(btrim(p->>'actualPart')) <> upper(rq.part_no))
     or (btrim(coalesce(p->>'actualName','')) <> '' and btrim(p->>'actualName') <> rq.name) then
    if btrim(coalesce(p->>'actualPart','')) <> '' and upper(btrim(p->>'actualPart')) <> upper(rq.part_no) then
      if exists (select 1 from receipts c where c.source = 'ใบเบิก' and c.doc_no = v_doc and c.part_no = rq.part_no) then
        raise exception 'ใบเบิกนี้รับบางส่วนไปแล้วด้วย P/N เดิม (%) ให้รับด้วย P/N เดิม แล้วไปแก้ที่ล็อตในคลัง', rq.part_no; end if;
      if exists (select 1 from requisitions x where x.doc_no = v_doc and x.seq <> rq.seq and not x.cancelled and upper(x.part_no) = upper(btrim(p->>'actualPart'))) then
        raise exception 'ใบเบิกนี้มี P/N % อยู่แล้วอีกรายการหนึ่ง', btrim(p->>'actualPart'); end if;
    end if;
    perform fn_log(p->>'by', 'เปลี่ยน P/N ตอนรับ', v_doc, concat_ws(' | ', 'เบิก ' || rq.part_no || ' ' || rq.name,
      'ได้รับจริง ' || coalesce(nullif(btrim(p->>'actualPart'),''), rq.part_no) || ' ' || coalesce(nullif(btrim(p->>'actualName'),''), rq.name)));
    update requisitions set orig_part_no = case when orig_part_no = '' then part_no else orig_part_no end,
      orig_name = case when orig_name = '' then name else orig_name end,
      part_no = coalesce(nullif(btrim(p->>'actualPart'),''), part_no), name = coalesce(nullif(btrim(p->>'actualName'),''), name)
     where seq = rq.seq;
    select * into rq from requisitions where seq = rq.seq; v_part := rq.part_no;
  end if;
$b$;
  d := replace(d, E'  if v_qty <= 0 then raise exception ''กรุณากรอกจำนวนที่รับ''; end if;\n', blk);
  if position('actualPart' in d) = 0 then raise exception 'replace failed'; end if;
  execute d;
end $$;

create or replace function public.rpc_close_requisition(p jsonb) returns jsonb
language plpgsql security definer set search_path to 'public' as $$
declare rq record; done numeric; why text := btrim(coalesce(p->>'reason','')); seqq bigint := nullif(p->>'seq','')::bigint;
begin
  perform fn_lock();
  select * into rq from requisitions where (seq = seqq or (seqq is null and doc_no = btrim(coalesce(p->>'docNo','')) and part_no = btrim(coalesce(p->>'part',''))))
    and not cancelled order by seq limit 1;
  if not found then raise exception 'ไม่พบใบเบิก'; end if;
  select coalesce(sum(c.qty),0) into done from receipts c where c.source = 'ใบเบิก' and c.doc_no = rq.doc_no and c.part_no = rq.part_no;
  if done <= 0 then raise exception 'ยังไม่ได้รับพัสดุเลย ถ้าไม่ต้องการแล้วให้ยกเลิกใบเบิกแทน'; end if;
  if done >= rq.qty then raise exception 'ใบเบิกนี้รับครบแล้ว'; end if;
  update requisitions set orig_qty = coalesce(orig_qty, qty), qty = done, pay_date = coalesce(pay_date, fn_today()),
    close_note = concat_ws(' | ', nullif(close_note,''), 'ปิดใบเบิก: เบิก ' || fn_qtytxt(rq.qty) || ' ได้รับ ' || fn_qtytxt(done) || coalesce(' · ' || nullif(why,''), ''))
   where seq = rq.seq;
  perform fn_log(p->>'by', 'ปิดใบเบิก (ได้ไม่ครบ)', rq.doc_no, concat_ws(' | ', rq.part_no, 'เบิก ' || fn_qtytxt(rq.qty) || ' ได้รับ ' || fn_qtytxt(done), nullif(why,'')));
  return jsonb_build_object('ok', true, 'asked', rq.qty, 'got', done);
end $$;
grant execute on function public.rpc_close_requisition(jsonb) to anon;

-- ให้ rpc_submit_receive_batch ส่ง actualPart / actualName ต่อให้ fn_receive_core
do $$ declare d text; begin
  select pg_get_functiondef('public.rpc_submit_receive_batch(jsonb)'::regprocedure) into d;
  d := replace(d, '''part'', it->>''part'',', '''part'', it->>''part'', ''actualPart'', it->>''actualPart'', ''actualName'', it->>''actualName'',');
  execute d;
end $$;
