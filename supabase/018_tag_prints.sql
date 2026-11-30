-- บันทึกว่าล็อตไหนพิมพ์ป้าย (QR) ไปแล้ว ใช้กับหน้า "พิมพ์ป้ายหลายใบ"
create table if not exists tag_prints (
  receipt_seq bigint primary key,
  printed_at  timestamptz not null default now(),
  printed_by  text not null default '',
  times       int not null default 1
);
alter table tag_prints enable row level security;

create or replace function rpc_get_tag_prints() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(receipt_seq::text, to_char(printed_at at time zone 'Asia/Bangkok', 'YYYY-MM-DD')), '{}'::jsonb) from tag_prints
$$;

create or replace function rpc_mark_tags_printed(p jsonb) returns jsonb language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into tag_prints (receipt_seq, printed_by)
    select x::bigint, coalesce(p->>'by', '') from jsonb_array_elements_text(coalesce(p->'seqs', '[]'::jsonb)) x
  on conflict (receipt_seq) do update set printed_at = now(), printed_by = excluded.printed_by, times = tag_prints.times + 1;
  get diagnostics n = row_count;
  perform fn_log(p->>'by', 'พิมพ์ป้าย QR', '', n || ' ใบ');
  return jsonb_build_object('ok', true, 'n', n);
end $$;

grant execute on function rpc_get_tag_prints() to anon;
grant execute on function rpc_mark_tags_printed(jsonb) to anon;
