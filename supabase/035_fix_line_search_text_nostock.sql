-- 035: แก้บั๊ก fn_line_search_text — พัสดุที่มีในระบบแต่ไม่มีของคงคลัง (⚪) ทำให้ error "malformed array literal"
-- สาเหตุ: text[] || 'ข้อความ' (unknown literal ถูกตีเป็น array) → ใส่ ::text
do $$ declare d text; begin
  select pg_get_functiondef(oid) into d from pg_proc where proname='fn_line_search_text' and pronamespace='public'::regnamespace;
  d := replace(d, '|| ''มีในระบบ แต่ไม่มีของคงคลัง'';', '|| ''มีในระบบ แต่ไม่มีของคงคลัง''::text;');
  if position('::text;' in d) = 0 then raise exception 'pattern not found'; end if;
  execute d;
end $$;
