-- 030: แก้ไขวันหมดอายุของล็อตในคลัง (rpc_edit_lot รับ p.expire = 'YYYY-MM-DD' หรือ '' เพื่อล้าง)
--      และ rpc_get_stock ส่ง expireIso ให้ฟอร์ม
do $$
declare d text;
begin
  d := pg_get_functiondef('rpc_edit_lot(jsonb)'::regprocedure);
  if position('old_exp' in d) = 0 then
    d := replace(d, '  if coalesce(array_length(changes,1),0) = 0 then',
$q$  if p ? 'expire' then
    declare old_exp date := r.expire_date; new_exp date := fn_date(nullif(btrim(coalesce(p->>'expire','')),''));
    begin
      if new_exp is distinct from old_exp then
        update receipts set expire_date = new_exp where seq = seq_;
        changes := changes || ('วันหมดอายุ ' || coalesce(fn_thai(old_exp),'(ว่าง)') || ' → ' || coalesce(fn_thai(new_exp),'(ว่าง)'));
      end if;
    end;
  end if;
  if coalesce(array_length(changes,1),0) = 0 then$q$);
    execute d;
  end if;
  d := pg_get_functiondef('rpc_get_stock()'::regprocedure);
  if position('expireIso' in d) = 0 then
    d := replace(d, '''expire'', fn_thai(l.expire_date),', '''expire'', fn_thai(l.expire_date), ''expireIso'', coalesce(l.expire_date::text,''''),');
    execute d;
  end if;
end $$;
