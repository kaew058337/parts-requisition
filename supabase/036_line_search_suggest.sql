-- 036: ค้นพัสดุทางไลน์ไม่พบ → เสนอ P/N ที่สะกดใกล้เคียง (ไม่เกิน 5 รายการ) "หรือหมายถึง ...?"
create extension if not exists fuzzystrmatch with schema extensions;

create or replace function fn_line_suggest(q text) returns text language plpgsql stable security definer set search_path = public, extensions as $$
declare n text := fn_srch_n(q); mx int; out text[] := '{}'; r record;
begin
  if length(n) < 4 or length(n) > 40 then return ''; end if;
  mx := case when length(n) <= 6 then 1 else 2 end;
  for r in
    with src as (select part_no, name from requisitions union all select part_no, name from receipts union all select part_no, name from issues),
    p as (select part_no, (array_agg(name) filter (where coalesce(name,'') <> ''))[1] as name from src where part_no <> '' group by part_no),
    st as (select part_no, sum(remain) q from v_lots where remain > 0 group by part_no)
    select p.part_no, p.name, coalesce(st.q, 0) stock, levenshtein(n, fn_srch_n(p.part_no)) d
    from p left join st using (part_no)
    where length(fn_srch_n(p.part_no)) between length(n) - 2 and length(n) + 2 and levenshtein(n, fn_srch_n(p.part_no)) <= mx
    order by d, p.part_no limit 5 loop
    out := out || ('  • ' || r.part_no || coalesce(' · ' || nullif(r.name,''), '') || case when r.stock > 0 then ' (มีของ ' || r.stock || ')' else ' (ไม่มีของคงคลัง)' end);
  end loop;
  if cardinality(out) = 0 then return ''; end if;
  return '🔎 หรือหมายถึง' || E'\n' || array_to_string(out, E'\n') || E'\n' || 'พิมพ์ "เช็ค" ตามด้วย P/N ที่ถูกต้องเพื่อดูรายละเอียด';
end $$;
revoke all on function fn_line_suggest(text) from public, anon, authenticated;

do $$ declare d text; begin
  select pg_get_functiondef(oid) into d from pg_proc where proname='fn_line_search_text' and pronamespace='public'::regnamespace;
  if position('fn_line_suggest' in d) = 0 then
    d := replace(d, 'declare res jsonb', 'declare sug text; res jsonb');
    d := replace(d, 'if jsonb_array_length(res->''results'') = 0 then',
      'if jsonb_array_length(res->''results'') = 0 then' || E'\n    sug := fn_line_suggest(q);\n    if sug <> '''' then return ''❌ ไม่พบ "'' || q || ''" ในระบบ'' || E''\n\n'' || sug; end if;');
    if position('fn_line_suggest' in d) = 0 then raise exception 'pattern not found'; end if;
    execute d;
  end if;
end $$;
