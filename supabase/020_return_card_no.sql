-- ใบส่งคืน: เพิ่มหมายเลขการ์ด (กรอกเอง)
alter table returns_out add column if not exists card_no text not null default '';
do $$ declare d text; begin
  select pg_get_functiondef('public.rpc_submit_return(jsonb)'::regprocedure) into d;
  d := replace(d, 'letter_no, condition)', 'letter_no, condition, card_no)');
  d := replace(d, 'btrim(coalesce(p->>''condition'','''')));', 'btrim(coalesce(p->>''condition'','''')), btrim(coalesce(p->>''cardNo'','''')));');
  execute d;
  select pg_get_functiondef('public.rpc_get_history(text,integer)'::regprocedure) into d;
  d := replace(d, '"สภาพพัสดุ"]', '"สภาพพัสดุ","หมายเลขการ์ด"]');
  d := replace(d, 'letter_no, condition) order by seq desc', 'letter_no, condition, card_no) order by seq desc');
  d := replace(d, 'letter_no, condition) order by recorded_at desc', 'letter_no, condition, card_no) order by recorded_at desc');
  execute d;
end $$;
