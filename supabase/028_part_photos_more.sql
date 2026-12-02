-- 028: รูปพัสดุเพิ่มได้สูงสุด 3 รูปต่อ Part (รูปหลักเดิมอยู่ part_photos ; รูปเสริมช่อง 1,2 อยู่ part_photo_more)
-- path ของรูปเสริมเป็นคีย์ไม่ซ้ำต่อครั้งที่อัปโหลด (ไฟล์ <path>.jpg และ <path>_t.jpg ใน bucket part-photos)
create table if not exists public.part_photo_more(
  part_no text not null, idx smallint not null check (idx in (1,2)), path text not null,
  updated_at timestamptz not null default now(), updated_by text not null default '',
  primary key (part_no, idx));
alter table public.part_photo_more enable row level security;

create or replace function public.rpc_get_part_photos() returns jsonb language sql stable security definer set search_path=public as $$
  select coalesce(jsonb_object_agg(a.part_no, jsonb_build_object('p',a.path,'t',(extract(epoch from a.updated_at)*1000)::bigint,
    'more', coalesce((select jsonb_agg(jsonb_build_object('i',m.idx,'p',m.path,'t',(extract(epoch from m.updated_at)*1000)::bigint) order by m.idx)
                       from part_photo_more m where m.part_no=a.part_no),'[]'::jsonb))),'{}'::jsonb) from part_photos a $$;

create or replace function public.rpc_set_part_photo_more(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare pn text := btrim(coalesce(p->>'part','')); pa text := btrim(coalesce(p->>'path','')); b text := coalesce(p->>'by','');
        ix int := nullif(p->>'idx','')::int; old text;
begin
  if pn='' or pa='' then raise exception 'ไม่มี Part number หรือไฟล์รูป'; end if;
  if ix is null or ix not in (1,2) then raise exception 'ตำแหน่งรูปไม่ถูกต้อง (รูปเสริมมีได้ 2 รูป)'; end if;
  if not exists (select 1 from part_photos where part_no=pn) then raise exception 'ต้องมีรูปหลักของ Part นี้ก่อน'; end if;
  select path into old from part_photo_more where part_no=pn and idx=ix;
  insert into part_photo_more(part_no,idx,path,updated_at,updated_by) values (pn,ix,pa,now(),b)
    on conflict (part_no,idx) do update set path=excluded.path, updated_at=now(), updated_by=excluded.updated_by;
  insert into activity_log(at,user_name,action,doc_no,detail) values (now(), b, 'รูปพัสดุ', '', case when old is null then 'เพิ่มรูปที่ ' else 'เปลี่ยนรูปที่ ' end||(ix+1)||' '||pn);
  return jsonb_build_object('ok',true,'old',old);
end $$;

create or replace function public.rpc_delete_part_photo_more(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare pn text := btrim(coalesce(p->>'part','')); b text := coalesce(p->>'by',''); ix int := nullif(p->>'idx','')::int; old text;
begin
  delete from part_photo_more where part_no=pn and idx=ix returning path into old;
  if old is not null then insert into activity_log(at,user_name,action,doc_no,detail) values (now(), b, 'รูปพัสดุ', '', 'ลบรูปที่ '||(ix+1)||' '||pn); end if;
  return jsonb_build_object('ok',true,'old',old);
end $$;

-- ลบรูปหลัก: ถ้ามีรูปเสริม ให้รูปเสริมลำดับแรกขึ้นเป็นรูปหลักแทน (ไม่ต้องย้ายไฟล์ เพราะ path เป็นคีย์)
create or replace function public.rpc_delete_part_photo(p jsonb) returns jsonb language plpgsql security definer set search_path=public as $$
declare pn text := btrim(coalesce(p->>'part','')); b text := coalesce(p->>'by',''); oldp text; nx record;
begin
  select path into oldp from part_photos where part_no=pn;
  select * into nx from part_photo_more where part_no=pn order by idx limit 1;
  if found then
    update part_photos set path=nx.path, updated_at=now(), updated_by=b where part_no=pn;
    delete from part_photo_more where part_no=pn and idx=nx.idx;
  else
    delete from part_photos where part_no=pn;
  end if;
  insert into activity_log(at,user_name,action,doc_no,detail) values (now(), b, 'รูปพัสดุ', '', 'ลบรูปหลัก '||pn);
  return jsonb_build_object('ok',true,'old',oldp);
end $$;
grant execute on function public.rpc_get_part_photos() to anon;
grant execute on function public.rpc_set_part_photo_more(jsonb) to anon;
grant execute on function public.rpc_delete_part_photo_more(jsonb) to anon;
grant execute on function public.rpc_delete_part_photo(jsonb) to anon;
