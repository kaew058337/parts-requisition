-- 040: ค้นพัสดุจากข้อความที่บอตอ่านได้จากรูป (Cloudflare Workers AI) — ส่ง tokens (P/N, S/N ที่อ่านได้) เข้ามา
-- เฉพาะ token ที่มีตัวเลขและยาว ≥5 ตัว (หลัง normalize) · ใช้ fn_line_search_text เดิมค้นทีละตัว · เก็บเฉพาะที่พบ (ไม่ใช่ ❌) · ไม่พบเลย = '' (บอตเงียบในกลุ่ม)
create or replace function fn_line_search_image(tokens text[]) returns jsonb language plpgsql security definer set search_path = public as $$
declare t text; n text; r text; seen text[] := '{}'; hit text[] := '{}'; out text[] := '{}'; k text; cnt int := 0;
begin
  foreach t in array coalesce(tokens, '{}') loop
    exit when cnt >= 8;
    n := fn_srch_n(t);
    continue when length(n) < 5 or n !~ '[0-9]' or n = any(seen);
    seen := seen || n; cnt := cnt + 1;
    r := fn_line_search_text(t);
    continue when r is null or left(r, 1) = '❌';
    k := split_part(r, E'\n', 1);
    continue when k = any(hit);
    hit := hit || k;
    out := out || r;
  end loop;
  return jsonb_build_object('text', array_to_string(out, E'\n\n'), 'matched', cardinality(out), 'tried', cnt);
end $$;
revoke all on function fn_line_search_image(text[]) from public, anon, authenticated;
grant execute on function fn_line_search_image(text[]) to service_role;
