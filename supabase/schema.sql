--Antigravity JSVH 20261228 INICIO
-- Esquema de base de datos para Recuerdame (Citas medicas familiares) --Antigravity JSVH 20261228
-- Ejecutar en Supabase -> SQL Editor --Antigravity JSVH 20261228

create extension if not exists "pgcrypto"; --Antigravity JSVH 20261228

-- 1. Tablas principales --Antigravity JSVH 20261228
create table if not exists public.families ( --Antigravity JSVH 20261228
  id uuid primary key default gen_random_uuid(), --Antigravity JSVH 20261228
  name text not null, --Antigravity JSVH 20261228
  invite_code text not null unique, --Antigravity JSVH 20261228
  created_by uuid references auth.users(id) on delete set null, --Antigravity JSVH 20261228
  created_at timestamptz not null default now() --Antigravity JSVH 20261228
); --Antigravity JSVH 20261228

create table if not exists public.family_members ( --Antigravity JSVH 20261228
  id uuid primary key default gen_random_uuid(), --Antigravity JSVH 20261228
  family_id uuid not null references public.families(id) on delete cascade, --Antigravity JSVH 20261228
  user_id uuid not null references auth.users(id) on delete cascade, --Antigravity JSVH 20261228
  role text not null default 'member' check (role in ('admin', 'member')), --Antigravity JSVH 20261228
  display_name text not null default '', --Antigravity JSVH 20261228
  created_at timestamptz not null default now(), --Antigravity JSVH 20261228
  unique (family_id, user_id) --Antigravity JSVH 20261228
); --Antigravity JSVH 20261228

create table if not exists public.patients ( --Antigravity JSVH 20261228
  id uuid primary key default gen_random_uuid(), --Antigravity JSVH 20261228
  family_id uuid not null references public.families(id) on delete cascade, --Antigravity JSVH 20261228
  full_name text not null, --Antigravity JSVH 20261228
  relationship text not null default 'Familiar', --Antigravity JSVH 20261228
  birth_date date, --Antigravity JSVH 20261228
  color_hex text not null default '#0D9488', --Antigravity JSVH 20261228
  notes text, --Antigravity JSVH 20261228
  created_at timestamptz not null default now() --Antigravity JSVH 20261228
); --Antigravity JSVH 20261228

create table if not exists public.appointments ( --Antigravity JSVH 20261228
  id uuid primary key default gen_random_uuid(), --Antigravity JSVH 20261228
  family_id uuid not null references public.families(id) on delete cascade, --Antigravity JSVH 20261228
  patient_id uuid not null references public.patients(id) on delete cascade, --Antigravity JSVH 20261228
  specialty text not null, --Antigravity JSVH 20261228
  doctor_name text, --Antigravity JSVH 20261228
  clinic_name text, --Antigravity JSVH 20261228
  address text not null, --Antigravity JSVH 20261228
  appointment_at timestamptz not null, --Antigravity JSVH 20261228
  reminder_hours_before integer not null default 24 check (reminder_hours_before >= 1 and reminder_hours_before <= 168), --Antigravity JSVH 20261228
  status text not null default 'scheduled' check (status in ('scheduled', 'completed', 'cancelled')), --Antigravity JSVH 20261228
  notes text, --Antigravity JSVH 20261228
  created_by uuid references auth.users(id) on delete set null, --Antigravity JSVH 20261228
  created_at timestamptz not null default now(), --Antigravity JSVH 20261228
  updated_at timestamptz not null default now() --Antigravity JSVH 20261228
); --Antigravity JSVH 20261228

create table if not exists public.exam_documents ( --Antigravity JSVH 20261228
  id uuid primary key default gen_random_uuid(), --Antigravity JSVH 20261228
  family_id uuid not null references public.families(id) on delete cascade, --Antigravity JSVH 20261228
  patient_id uuid not null references public.patients(id) on delete cascade, --Antigravity JSVH 20261228
  appointment_id uuid references public.appointments(id) on delete set null, --Antigravity JSVH 20261228
  title text not null, --Antigravity JSVH 20261228
  file_name text not null, --Antigravity JSVH 20261228
  file_type text not null check (file_type in ('jpg', 'pdf')), --Antigravity JSVH 20261228
  mime_type text not null, --Antigravity JSVH 20261228
  storage_path text not null, --Antigravity JSVH 20261228
  file_size_bytes bigint, --Antigravity JSVH 20261228
  exam_date date not null default current_date, --Antigravity JSVH 20261228
  notes text, --Antigravity JSVH 20261228
  uploaded_by uuid references auth.users(id) on delete set null, --Antigravity JSVH 20261228
  created_at timestamptz not null default now() --Antigravity JSVH 20261228
); --Antigravity JSVH 20261228

-- 2. Indices para consultas frecuentes --Antigravity JSVH 20261228
create index if not exists idx_family_members_user on public.family_members(user_id); --Antigravity JSVH 20261228
create index if not exists idx_patients_family on public.patients(family_id); --Antigravity JSVH 20261228
create index if not exists idx_appointments_family_date on public.appointments(family_id, appointment_at); --Antigravity JSVH 20261228
create index if not exists idx_exam_documents_family_patient on public.exam_documents(family_id, patient_id); --Antigravity JSVH 20261228

-- 3. Trigger para actualizar updated_at --Antigravity JSVH 20261228
create or replace function public.set_updated_at() --Antigravity JSVH 20261228
returns trigger --Antigravity JSVH 20261228
language plpgsql --Antigravity JSVH 20261228
as $$ --Antigravity JSVH 20261228
begin --Antigravity JSVH 20261228
  new.updated_at = now(); --Antigravity JSVH 20261228
  return new; --Antigravity JSVH 20261228
end; --Antigravity JSVH 20261228
$$; --Antigravity JSVH 20261228

drop trigger if exists trg_appointments_updated_at on public.appointments; --Antigravity JSVH 20261228
create trigger trg_appointments_updated_at --Antigravity JSVH 20261228
  before update on public.appointments --Antigravity JSVH 20261228
  for each row execute function public.set_updated_at(); --Antigravity JSVH 20261228

-- 4. Funciones seguras para pertenencia familiar y acceso --Antigravity JSVH 20261228
create or replace function public.is_family_member(p_family_id uuid) --Antigravity JSVH 20261228
returns boolean --Antigravity JSVH 20261228
language sql --Antigravity JSVH 20261228
security definer --Antigravity JSVH 20261228
set search_path = public --Antigravity JSVH 20261228
stable --Antigravity JSVH 20261228
as $$ --Antigravity JSVH 20261228
  select exists ( --Antigravity JSVH 20261228
    select 1 --Antigravity JSVH 20261228
    from public.family_members fm --Antigravity JSVH 20261228
    where fm.family_id = p_family_id --Antigravity JSVH 20261228
      and fm.user_id = auth.uid() --Antigravity JSVH 20261228
  ); --Antigravity JSVH 20261228
$$; --Antigravity JSVH 20261228

create or replace function public.create_family_with_admin( --Antigravity JSVH 20261228
  p_family_name text, --Antigravity JSVH 20261228
  p_display_name text default '' --Antigravity JSVH 20261228
) --Antigravity JSVH 20261228
returns public.families --Antigravity JSVH 20261228
language plpgsql --Antigravity JSVH 20261228
security definer --Antigravity JSVH 20261228
--set search_path = public --Antigravity JSVH 20261229
set search_path = public, extensions --Antigravity JSVH 20261229
as $$ --Antigravity JSVH 20261228
declare --Antigravity JSVH 20261228
  v_user_id uuid := auth.uid(); --Antigravity JSVH 20261228
  v_code text; --Antigravity JSVH 20261228
  v_family public.families; --Antigravity JSVH 20261228
begin --Antigravity JSVH 20261228
  if v_user_id is null then --Antigravity JSVH 20261228
    raise exception 'Debes iniciar sesion para crear una familia'; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228

  --v_code := upper(substr(encode(gen_random_bytes(4), 'hex'), 1, 6)); --Antigravity JSVH 20261229
  --Antigravity JSVH 20261229 INICIO
  loop --Antigravity JSVH 20261229
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6)); --Antigravity JSVH 20261229
    exit when not exists (select 1 from public.families where invite_code = v_code); --Antigravity JSVH 20261229
  end loop; --Antigravity JSVH 20261229
  --Antigravity JSVH 20261229 FIN

  insert into public.families (name, invite_code, created_by) --Antigravity JSVH 20261228
  values (trim(p_family_name), v_code, v_user_id) --Antigravity JSVH 20261228
  returning * into v_family; --Antigravity JSVH 20261228

  insert into public.family_members (family_id, user_id, role, display_name) --Antigravity JSVH 20261228
  values (v_family.id, v_user_id, 'admin', coalesce(nullif(trim(p_display_name), ''), 'Administrador')); --Antigravity JSVH 20261228

  return v_family; --Antigravity JSVH 20261228
end; --Antigravity JSVH 20261228
$$; --Antigravity JSVH 20261228

create or replace function public.join_family_by_code( --Antigravity JSVH 20261228
  p_invite_code text, --Antigravity JSVH 20261228
  p_display_name text default '' --Antigravity JSVH 20261228
) --Antigravity JSVH 20261228
returns public.families --Antigravity JSVH 20261228
language plpgsql --Antigravity JSVH 20261228
security definer --Antigravity JSVH 20261228
set search_path = public --Antigravity JSVH 20261228
as $$ --Antigravity JSVH 20261228
declare --Antigravity JSVH 20261228
  v_user_id uuid := auth.uid(); --Antigravity JSVH 20261228
  v_family public.families; --Antigravity JSVH 20261228
begin --Antigravity JSVH 20261228
  if v_user_id is null then --Antigravity JSVH 20261228
    raise exception 'Debes iniciar sesion para unirte a una familia'; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228

  select * into v_family --Antigravity JSVH 20261228
  from public.families --Antigravity JSVH 20261228
  where upper(invite_code) = upper(trim(p_invite_code)) --Antigravity JSVH 20261228
  limit 1; --Antigravity JSVH 20261228

  if v_family.id is null then --Antigravity JSVH 20261228
    raise exception 'Codigo familiar no encontrado'; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228

  insert into public.family_members (family_id, user_id, role, display_name) --Antigravity JSVH 20261228
  values (v_family.id, v_user_id, 'member', coalesce(nullif(trim(p_display_name), ''), 'Familiar')) --Antigravity JSVH 20261228
  on conflict (family_id, user_id) do nothing; --Antigravity JSVH 20261228

  return v_family; --Antigravity JSVH 20261228
end; --Antigravity JSVH 20261228
$$; --Antigravity JSVH 20261228

-- 5. Row Level Security (RLS) --Antigravity JSVH 20261228
alter table public.families enable row level security; --Antigravity JSVH 20261228
alter table public.family_members enable row level security; --Antigravity JSVH 20261228
alter table public.patients enable row level security; --Antigravity JSVH 20261228
alter table public.appointments enable row level security; --Antigravity JSVH 20261228
alter table public.exam_documents enable row level security; --Antigravity JSVH 20261228

drop policy if exists "families_select_member" on public.families; --Antigravity JSVH 20261228
create policy "families_select_member" on public.families --Antigravity JSVH 20261228
  for select using (public.is_family_member(id)); --Antigravity JSVH 20261228

drop policy if exists "families_update_member" on public.families; --Antigravity JSVH 20261228
drop policy if exists "families_update_admin" on public.families; --Antigravity JSVH 20261228
create policy "families_update_admin" on public.families --Antigravity JSVH 20261228
  for update using ( --Antigravity JSVH 20261228
    exists ( --Antigravity JSVH 20261228
      select 1 from public.family_members fm --Antigravity JSVH 20261228
      where fm.family_id = id --Antigravity JSVH 20261228
        and fm.user_id = auth.uid() --Antigravity JSVH 20261228
        and fm.role = 'admin' --Antigravity JSVH 20261228
    ) --Antigravity JSVH 20261228
  ); --Antigravity JSVH 20261228

drop policy if exists "family_members_select_member" on public.family_members; --Antigravity JSVH 20261228
create policy "family_members_select_member" on public.family_members --Antigravity JSVH 20261228
  for select using (public.is_family_member(family_id)); --Antigravity JSVH 20261228

drop policy if exists "patients_all_member" on public.patients; --Antigravity JSVH 20261228
create policy "patients_all_member" on public.patients --Antigravity JSVH 20261228
  for all using (public.is_family_member(family_id)) --Antigravity JSVH 20261228
  with check (public.is_family_member(family_id)); --Antigravity JSVH 20261228

drop policy if exists "appointments_all_member" on public.appointments; --Antigravity JSVH 20261228
create policy "appointments_all_member" on public.appointments --Antigravity JSVH 20261228
  for all using (public.is_family_member(family_id)) --Antigravity JSVH 20261228
  with check (public.is_family_member(family_id)); --Antigravity JSVH 20261228

drop policy if exists "exam_documents_all_member" on public.exam_documents; --Antigravity JSVH 20261228
create policy "exam_documents_all_member" on public.exam_documents --Antigravity JSVH 20261228
  for all using (public.is_family_member(family_id)) --Antigravity JSVH 20261228
  with check (public.is_family_member(family_id)); --Antigravity JSVH 20261228

-- 6. Bucket privado de Storage para examenes JPG y PDF --Antigravity JSVH 20261228
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) --Antigravity JSVH 20261228
values ( --Antigravity JSVH 20261228
  'medical-exams', --Antigravity JSVH 20261228
  'medical-exams', --Antigravity JSVH 20261228
  false, --Antigravity JSVH 20261228
  15728640, --Antigravity JSVH 20261228
  array['image/jpeg', 'image/jpg', 'application/pdf'] --Antigravity JSVH 20261228
) --Antigravity JSVH 20261228
on conflict (id) do update set --Antigravity JSVH 20261228
  file_size_limit = excluded.file_size_limit, --Antigravity JSVH 20261228
  allowed_mime_types = excluded.allowed_mime_types; --Antigravity JSVH 20261228

drop policy if exists "medical_exams_select" on storage.objects; --Antigravity JSVH 20261228
create policy "medical_exams_select" on storage.objects --Antigravity JSVH 20261228
  for select to authenticated --Antigravity JSVH 20261228
  using ( --Antigravity JSVH 20261228
    bucket_id = 'medical-exams' --Antigravity JSVH 20261228
    and public.is_family_member(((storage.foldername(name))[1])::uuid) --Antigravity JSVH 20261228
  ); --Antigravity JSVH 20261228

drop policy if exists "medical_exams_insert" on storage.objects; --Antigravity JSVH 20261228
create policy "medical_exams_insert" on storage.objects --Antigravity JSVH 20261228
  for insert to authenticated --Antigravity JSVH 20261228
  with check ( --Antigravity JSVH 20261228
    bucket_id = 'medical-exams' --Antigravity JSVH 20261228
    and public.is_family_member(((storage.foldername(name))[1])::uuid) --Antigravity JSVH 20261228
  ); --Antigravity JSVH 20261228

drop policy if exists "medical_exams_delete" on storage.objects; --Antigravity JSVH 20261228
create policy "medical_exams_delete" on storage.objects --Antigravity JSVH 20261228
  for delete to authenticated --Antigravity JSVH 20261228
  using ( --Antigravity JSVH 20261228
    bucket_id = 'medical-exams' --Antigravity JSVH 20261228
    and public.is_family_member(((storage.foldername(name))[1])::uuid) --Antigravity JSVH 20261228
  ); --Antigravity JSVH 20261228

-- 7. Habilitar Realtime para sincronizacion inmediata entre telefonos --Antigravity JSVH 20261228
do $$ --Antigravity JSVH 20261228
begin --Antigravity JSVH 20261228
  if not exists ( --Antigravity JSVH 20261228
    select 1 from pg_publication_tables --Antigravity JSVH 20261228
    where pubname = 'supabase_realtime' and tablename = 'patients' --Antigravity JSVH 20261228
  ) then --Antigravity JSVH 20261228
    alter publication supabase_realtime add table public.patients; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228

  if not exists ( --Antigravity JSVH 20261228
    select 1 from pg_publication_tables --Antigravity JSVH 20261228
    where pubname = 'supabase_realtime' and tablename = 'appointments' --Antigravity JSVH 20261228
  ) then --Antigravity JSVH 20261228
    alter publication supabase_realtime add table public.appointments; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228

  if not exists ( --Antigravity JSVH 20261228
    select 1 from pg_publication_tables --Antigravity JSVH 20261228
    where pubname = 'supabase_realtime' and tablename = 'exam_documents' --Antigravity JSVH 20261228
  ) then --Antigravity JSVH 20261228
    alter publication supabase_realtime add table public.exam_documents; --Antigravity JSVH 20261228
  end if; --Antigravity JSVH 20261228
end; --Antigravity JSVH 20261228
$$; --Antigravity JSVH 20261228
--Antigravity JSVH 20261228 FIN
