-- แก้ไข/ยกเลิกใบเบิกให้ตรงบรรทัด (เลขเบิกเดียวมีหลายพัสดุได้): ส่ง p.row = ลำดับ
drop function if exists fn_req_editable(text);
create or replace function fn_req_editable(p_doc text, p_row text default null)
 returns requisitions language plpgsql stable as $f$
declare r requisitions; got numeric; d text := fn_docno(p_doc);
begin
  select * into r from requisitions
   where doc_no = d and (coalesce(p_row,'') = '' or seq::text = p_row) order by seq limit 1;
  if not found then raise exception 'ไม่พบใบเบิกเลขที่ %', p_doc; end if;
  if r.cancelled then raise exception 'ใบเบิกนี้ถูกยกเลิกแล้ว'; end if;
  if r.pay_date is not null then raise exception 'ใบเบิกนี้จ่ายแล้ว แก้ไขหรือยกเลิกไม่ได้'; end if;
  select coalesce(sum(c.qty),0) into got from receipts c where c.source = 'ใบเบิก' and c.doc_no = r.doc_no and c.part_no = r.part_no;
  if got > 0 then raise exception 'มีการรับพัสดุตามใบเบิกนี้ไปแล้ว แก้ไขหรือยกเลิกไม่ได้'; end if;
  return r;
end $f$;

do $m$
declare f text; s text;
begin
  foreach f in array array['rpc_cancel_requisition','rpc_edit_requisition'] loop
    s := replace(pg_get_functiondef(f::regproc), 'fn_req_editable(p->>''docNo'')', 'fn_req_editable(p->>''docNo'', p->>''row'')');
    execute s;
  end loop;
end $m$;
