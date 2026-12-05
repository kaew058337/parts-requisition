-- 033: เครื่องที่อยู่ระหว่าง C-check (ส่งให้ TAI 4-6 เดือน/ลำ)
--  เมื่อจ่ายพัสดุให้เครื่องที่อยู่ในรายการนี้ หน้าจอจะเติม "(c-check)" ต่อท้ายช่อง TAIL No. ให้อัตโนมัติ
create table if not exists public.c_check(
  machine text primary key, since date not null default current_date, note text not null default '',
  updated_at timestamptz not null default now(), updated_by text not null default '');
alter table public.c_check enable row level security;

create or replace function public.rpc_get_ccheck() returns jsonb language sql stable security definer set search_path=public as $$
  select coalesce(jsonb_agg(jsonb_build_object('machine', machine, 'since', to_char(since,'YYYY-MM-DD'), 'note', note) order by machine), '[]'::jsonb) from c_check
$$;

create or replace function public.rpc_set_ccheck(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare m text := btrim(coalesce(p->>'machine',''));
begin
  if m = '' then raise exception 'ไม่มีหมายเลขเครื่อง'; end if;
  if coalesce((p->>'on')::boolean,false) then
    insert into c_check(machine, since, note, updated_by)
    values (m, coalesce(nullif(p->>'since','')::date, current_date), btrim(coalesce(p->>'note','')), coalesce(p->>'by',''))
    on conflict (machine) do update set since = excluded.since, note = excluded.note, updated_at = now(), updated_by = excluded.updated_by;
  else
    delete from c_check where machine = m;
  end if;
  return jsonb_build_object('ok', true);
end $$;
grant execute on function public.rpc_get_ccheck(), public.rpc_set_ccheck(jsonb) to anon;
