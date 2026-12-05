-- RDR DTR · leave requests and employee avatars
-- Apply with `supabase db push`, or paste into the Supabase SQL editor.

-- ---------------------------------------------------------------------------
-- Leave requests
-- ---------------------------------------------------------------------------

create table if not exists public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  start_date date not null,
  end_date date not null,
  reason text not null
    check (reason in (
      'sick',
      'vacation',
      'emergency',
      'personal',
      'unpaid',
      'bereavement',
      'other'
    )),
  note text,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'cancelled')),
  reviewed_by uuid references public.profiles (id) on delete set null,
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint leave_requests_date_order check (end_date >= start_date),
  constraint leave_requests_other_note check (
    reason <> 'other'
    or (note is not null and length(btrim(note)) > 0)
  )
);

create index if not exists leave_requests_user_range_idx
  on public.leave_requests (user_id, start_date desc);

create index if not exists leave_requests_status_range_idx
  on public.leave_requests (status, start_date);

drop trigger if exists leave_requests_set_updated_at on public.leave_requests;
create trigger leave_requests_set_updated_at
before update on public.leave_requests
for each row execute function public.set_updated_at();

-- Prevent a user from holding two active (pending or approved) requests that
-- share any calendar day. The inclusive `[]` bounds mean a request ending on
-- the 5th and another starting on the 5th collide.
create or replace function public.check_leave_overlap()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status in ('pending', 'approved') then
    if exists (
      select 1
      from public.leave_requests
      where user_id = new.user_id
        and status in ('pending', 'approved')
        and id <> new.id
        and daterange(start_date, end_date, '[]')
          && daterange(new.start_date, new.end_date, '[]')
    ) then
      raise exception 'This leave overlaps an existing leave request.'
        using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists leave_requests_no_overlap on public.leave_requests;
create trigger leave_requests_no_overlap
before insert or update on public.leave_requests
for each row execute function public.check_leave_overlap();

-- ---------------------------------------------------------------------------
-- Leave RPCs
-- ---------------------------------------------------------------------------

create or replace function public.cancel_leave(p_id uuid)
returns public.leave_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_row public.leave_requests;
begin
  if v_actor is null then
    raise exception 'Not authenticated.' using errcode = '28000';
  end if;

  select * into v_row
  from public.leave_requests
  where id = p_id
  for update;

  if not found then
    raise exception 'Leave request not found.' using errcode = 'P0002';
  end if;

  if v_row.user_id <> v_actor then
    raise exception 'You can only cancel your own leave.' using errcode = '42501';
  end if;

  if v_row.status <> 'pending' then
    raise exception 'Only pending leave can be cancelled.' using errcode = 'P0001';
  end if;

  update public.leave_requests
    set status = 'cancelled'
    where id = p_id
    returning * into v_row;

  insert into public.audit_log (actor_id, target_user_id, action, details)
  values (
    v_actor,
    v_row.user_id,
    'leave_cancel',
    jsonb_build_object(
      'leave_id', v_row.id,
      'start_date', v_row.start_date,
      'end_date', v_row.end_date,
      'reason', v_row.reason
    )
  );

  return v_row;
end;
$$;

create or replace function public.review_leave(
  p_id uuid,
  p_status text,
  p_note text default null
)
returns public.leave_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor uuid := auth.uid();
  v_row public.leave_requests;
begin
  if v_actor is null or not public.is_admin() then
    raise exception 'Only administrators can review leave.'
      using errcode = '42501';
  end if;

  if p_status not in ('approved', 'rejected') then
    raise exception 'Status must be approved or rejected.'
      using errcode = 'P0001';
  end if;

  select * into v_row
  from public.leave_requests
  where id = p_id
  for update;

  if not found then
    raise exception 'Leave request not found.' using errcode = 'P0002';
  end if;

  if v_row.status <> 'pending' then
    raise exception 'Only pending leave can be reviewed.' using errcode = 'P0001';
  end if;

  update public.leave_requests
    set status = p_status,
        reviewed_by = v_actor,
        reviewed_at = now(),
        review_note = p_note
    where id = p_id
    returning * into v_row;

  insert into public.audit_log (actor_id, target_user_id, action, details)
  values (
    v_actor,
    v_row.user_id,
    'leave_review',
    jsonb_build_object(
      'leave_id', v_row.id,
      'status', v_row.status,
      'start_date', v_row.start_date,
      'end_date', v_row.end_date,
      'reason', v_row.reason,
      'review_note', v_row.review_note
    )
  );

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- Avatar columns and setter
-- ---------------------------------------------------------------------------

alter table public.profiles
  add column if not exists avatar_path text;
alter table public.profiles
  add column if not exists avatar_updated_at timestamptz;

create or replace function public.set_my_avatar(p_path text)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_row public.profiles;
begin
  if v_uid is null then
    raise exception 'Not authenticated.' using errcode = '28000';
  end if;

  if p_path is not null and split_part(p_path, '/', 1) <> v_uid::text then
    raise exception 'Avatar path must live under your own folder.'
      using errcode = 'P0001';
  end if;

  update public.profiles
    set avatar_path = p_path,
        avatar_updated_at = case when p_path is null then avatar_updated_at
                                 else now() end
    where id = v_uid
    returning * into v_row;

  if not found then
    raise exception 'Profile not found.' using errcode = 'P0002';
  end if;

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- Row-level security
-- ---------------------------------------------------------------------------

alter table public.leave_requests enable row level security;

drop policy if exists "leave_select_self_or_admin" on public.leave_requests;
create policy "leave_select_self_or_admin"
  on public.leave_requests
  for select
  to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "leave_insert_own" on public.leave_requests;
create policy "leave_insert_own"
  on public.leave_requests
  for insert
  to authenticated
  with check (
    user_id = auth.uid()
    and status = 'pending'
    and reviewed_by is null
    and reviewed_at is null
  );

-- ---------------------------------------------------------------------------
-- Storage: private avatars bucket
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "avatars_read_authenticated" on storage.objects;
create policy "avatars_read_authenticated"
  on storage.objects
  for select
  to authenticated
  using (bucket_id = 'avatars');

drop policy if exists "avatars_insert_own_folder" on storage.objects;
create policy "avatars_insert_own_folder"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "avatars_update_own_folder" on storage.objects;
create policy "avatars_update_own_folder"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "avatars_delete_own_folder" on storage.objects;
create policy "avatars_delete_own_folder"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------

grant all on public.leave_requests to service_role;
grant select, insert on public.leave_requests to authenticated;

revoke all on function public.check_leave_overlap() from public;
revoke all on function public.cancel_leave(uuid) from public;
revoke all on function public.review_leave(uuid, text, text) from public;
revoke all on function public.set_my_avatar(text) from public;

grant execute on function public.cancel_leave(uuid) to authenticated;
grant execute on function public.review_leave(uuid, text, text) to authenticated;
grant execute on function public.set_my_avatar(text) to authenticated;
