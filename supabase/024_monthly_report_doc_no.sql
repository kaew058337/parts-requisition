-- รายงานสิ้นเปลือง: แต่ละแถวมี 'doc' = เลขที่ใบเบิก (รวมหลายใบคั่นด้วย , เมื่อ P/N+ราคา+บ.ตรงกัน)
do $$ declare d text; begin
  select pg_get_functiondef('public.rpc_get_monthly_report(jsonb)'::regprocedure) into d;
  d := replace(d, 'serial text, k text)', 'serial text, k text, doc text)');
  d := replace(d, 'fn_tail_remark(r.tail_no), r.serial_no, null', 'fn_tail_remark(r.tail_no), r.serial_no, null, r.doc_no');
  d := replace(d, '''serial'', serial) order by r0)', '''serial'', serial, ''doc'', doc) order by r0)');
  d := replace(d, 'min(rn) r0', 'min(rn) r0, string_agg(distinct doc, '', '') doc');
  execute d;
end $$;
