-- RDR DTR · initial schema, row-level security, and RPCs
-- Apply with `supabase db push`, or paste into the Supabase SQL editor.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
  full_name text not null,
  employee_code text not null,
  position text,
  department text,
  role text not null default 'employee'
    check (role in ('employee', 'admin')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists profiles_employee_code_key
  on public.profiles (lower(employee_code));

create index if not exists profiles_role_idx
  on public.profiles (role);

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  work_date date not null,
  time_in timestamptz,
  time_out timestamptz,
  status text not null default 'open'
    check (status in ('open', 'completed', 'missing_out', 'edited')),
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, work_date)
);

create index if not exists attendance_work_date_idx
  on public.attendance (work_date desc);

create index if not exists attendance_user_date_idx
  on public.attendance (user_id, work_date desc);

create table if not exists public.settings (
  id integer primary key check (id = 1),
  company_name text not null
    default 'RDR Maritime Consultancy Services',
  timezone text not null default 'Asia/Manila',
  work_start time not null default '08:00',
  work_end time not null default '17:00',
  grace_minutes integer not null default 10
    check (grace_minutes between 0 and 240),
  cut_off_type text not null default 'semi_monthly'
    check (cut_off_type = 'semi_monthly'),
  updated_at timestamptz not null default now()
);

insert into public.settings (id)
values (1)
on conflict (id) do nothing;

create table if not exists public.audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles (id) on delete set null,
  target_user_id uuid references public.profiles (id) on delete set null,
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists audit_log_created_idx
  on public.audit_log (created_at desc);

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and role = 'admin'
      and is_active
  );
$$;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists attendance_set_updated_at on public.attendance;
create trigger attendance_set_updated_at
before update on public.attendance
for each row execute function public.set_updated_at();

drop trigger if exists settings_set_updated_at on public.settings;
create trigger settings_set_updated_at
before update on public.settings
for each row execute function public.set_updated_at();

-- Create a profile whenever an auth user is created. New users always start
-- as inactive employees; only an admin (via the service-role Edge Function)
-- or a deliberate SQL edit can activate or promote them. This keeps public
-- sign-ups from provisioning usable accounts.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (
    id,
    email,
    full_name,
    employee_code,
    position,
    department,
    role,
    is_active
  )
  values (
    new.id,
    new.email,
    coalesce(
      nullif(new.raw_user_meta_data ->> 'full_name', ''),
      split_part(coalesce(new.email, ''), '@', 1)
    ),
    coalesce(
      nullif(new.raw_user_meta_data ->> 'employee_code', ''),
      'EMP-' || left(new.id::text, 8)
    ),
    nullif(new.raw_user_meta_data ->> 'position', ''),
    nullif(new.raw_user_meta_data ->> 'department', ''),
    'employee',
    false
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Attendance RPCs (employees cannot write attendance directly)
-- ---------------------------------------------------------------------------

create or replace function public.clock_in()
returns public.attendance
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles;
  v_today date := (now() at time zone 'Asia/Manila')::date;
  v_row public.attendance;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated.' using errcode = '28000';
  end if;

  select * into v_profile
  from public.profiles
  where id = auth.uid();

  if not found then
    raise exception 'Profile not found.' using errcode = 'P0002';
  end if;

  if not v_profile.is_active then
    raise exception 'This account is inactive.' using errcode = 'P0001';
  end if;

  select * into v_row
  from public.attendance
  where user_id = auth.uid()
    and work_date = v_today
  for update;

  if found then
    if v_row.time_in is not null then
      raise exception 'You already clocked in today.' using errcode = 'P0001';
    end if;
    update public.attendance
      set time_in = now(),
          status = 'open'
      where id = v_row.id
      returning * into v_row;
    return v_row;
  end if;

  insert into public.attendance (user_id, work_date, time_in, status)
  values (auth.uid(), v_today, now(), 'open')
  returning * into v_row;

  return v_row;
end;
$$;

create or replace function public.clock_out()
returns public.attendance
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile public.profiles;
  v_today date := (now() at time zone 'Asia/Manila')::date;
  v_row public.attendance;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated.' using errcode = '28000';
  end if;

  select * into v_profile
  from public.profiles
  where id = auth.uid();

  if not found then
    raise exception 'Profile not found.' using errcode = 'P0002';
  end if;

  if not v_profile.is_active then
    raise exception 'This account is inactive.' using errcode = 'P0001';
  end if;

  select * into v_row
  from public.attendance
  where user_id = auth.uid()
    and work_date = v_today
  for update;

  if not found or v_row.time_in is null then
    raise exception 'You have not clocked in today.' using errcode = 'P0001';
  end if;

  if v_row.time_out is not null then
    raise exception 'You already clocked out today.' using errcode = 'P0001';
  end if;

  update public.attendance
    set time_out = now(),
        status = case
          when v_row.status = 'edited' then 'edited'
          else 'completed'
        end
    where id = v_row.id
    returning * into v_row;

  return v_row;
end;
$$;

create or replace function public.admin_edit_attendance(
  p_id uuid,
  p_time_in timestamptz,
  p_time_out timestamptz default null,
  p_note text default null
)
returns public.attendance
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_row public.attendance;
begin
  if v_actor is null or not public.is_admin() then
    raise exception 'Only administrators can edit attendance.'
      using errcode = '42501';
  end if;

  if p_time_in is null then
    raise exception 'Time in is required.' using errcode = 'P0001';
  end if;

  if p_time_out is not null and p_time_out <= p_time_in then
    raise exception 'Time out must be after time in.' using errcode = 'P0001';
  end if;

  select * into v_row
  from public.attendance
  where id = p_id
  for update;

  if not found then
    raise exception 'Attendance record not found.' using errcode = 'P0002';
  end if;

  update public.attendance
    set time_in = p_time_in,
        time_out = p_time_out,
        status = case
          when p_time_out is null then 'missing_out'
          else 'edited'
        end,
        note = p_note
    where id = p_id
    returning * into v_row;

  insert into public.audit_log (
    actor_id,
    target_user_id,
    action,
    details
  )
  values (
    v_actor,
    v_row.user_id,
    'attendance_edit',
    jsonb_build_object(
      'attendance_id', v_row.id,
      'work_date', v_row.work_date,
      'time_in', v_row.time_in,
      'time_out', v_row.time_out,
      'note', v_row.note
    )
  );

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.attendance enable row level security;
alter table public.settings enable row level security;
alter table public.audit_log enable row level security;

-- profiles: read self, admins read everyone; only admins write.
drop policy if exists "profiles_select_self_or_admin" on public.profiles;
create policy "profiles_select_self_or_admin"
  on public.profiles
  for select
  to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists "profiles_admin_update" on public.profiles;
create policy "profiles_admin_update"
  on public.profiles
  for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "profiles_admin_insert" on public.profiles;
create policy "profiles_admin_insert"
  on public.profiles
  for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "profiles_admin_delete" on public.profiles;
create policy "profiles_admin_delete"
  on public.profiles
  for delete
  to authenticated
  using (public.is_admin());

-- attendance: read self, admins read everyone; only admins update.
drop policy if exists "attendance_select_self_or_admin" on public.attendance;
create policy "attendance_select_self_or_admin"
  on public.attendance
  for select
  to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "attendance_admin_update" on public.attendance;
create policy "attendance_admin_update"
  on public.attendance
  for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "attendance_admin_delete" on public.attendance;
create policy "attendance_admin_delete"
  on public.attendance
  for delete
  to authenticated
  using (public.is_admin());

-- settings: everyone reads; admins write.
drop policy if exists "settings_read_all" on public.settings;
create policy "settings_read_all"
  on public.settings
  for select
  to authenticated
  using (true);

drop policy if exists "settings_admin_insert" on public.settings;
create policy "settings_admin_insert"
  on public.settings
  for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "settings_admin_update" on public.settings;
create policy "settings_admin_update"
  on public.settings
  for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- audit log: admins read; writes come from security-definer RPCs.
drop policy if exists "audit_admin_read" on public.audit_log;
create policy "audit_admin_read"
  on public.audit_log
  for select
  to authenticated
  using (public.is_admin());

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------

grant usage on schema public to anon, authenticated, service_role;
grant all on public.profiles to service_role;
grant all on public.attendance to service_role;
grant all on public.settings to service_role;
grant all on public.audit_log to service_role;
grant usage, select on all sequences in schema public to service_role;

grant select on public.profiles to authenticated;
grant select on public.attendance to authenticated;
grant select on public.settings to authenticated;
grant select on public.audit_log to authenticated;
grant update on public.profiles to authenticated;
grant update on public.attendance to authenticated;
grant insert, update on public.settings to authenticated;

revoke all on function public.is_admin() from public;
revoke all on function public.clock_in() from public;
revoke all on function public.clock_out() from public;
revoke all on function public.admin_edit_attendance(
  uuid,
  timestamptz,
  timestamptz,
  text
) from public;
revoke all on function public.set_updated_at() from public;
revoke all on function public.handle_new_user() from public;

grant execute on function public.is_admin() to authenticated;
grant execute on function public.clock_in() to authenticated;
grant execute on function public.clock_out() to authenticated;
grant execute on function public.admin_edit_attendance(
  uuid,
  timestamptz,
  timestamptz,
  text
) to authenticated;
