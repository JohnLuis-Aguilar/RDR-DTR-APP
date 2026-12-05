-- RDR DTR · provision the two administrator profiles
-- Run in the Supabase SQL Editor AFTER creating/confirming both Auth users.
-- In the app, both accounts have identical admin dashboard permissions.

-- Move Denver out of the main-admin code if an earlier attempt already used it.
update public.profiles
set employee_code = 'ADMIN-002'
where lower(email) = lower('denverracosta17@gmail.com')
  and employee_code <> 'ADMIN-002';

-- John Luis Aguilar · main admin
insert into public.profiles (
  id, email, full_name, employee_code, position, role, is_active
)
select
  id, email, 'John Luis Aguilar', 'ADMIN-001', 'IT Officer', 'admin', true
from auth.users
where lower(email) = lower('johnluisaguilar81@gmail.com')
on conflict (id) do update set
  full_name = excluded.full_name,
  employee_code = excluded.employee_code,
  position = excluded.position,
  role = 'admin',
  is_active = true;

-- Denver R. Acosta · second admin
insert into public.profiles (
  id, email, full_name, employee_code, position, role, is_active
)
select
  id, email, 'Denver R. Acosta', 'ADMIN-002', 'General Manager', 'admin', true
from auth.users
where lower(email) = lower('denverracosta17@gmail.com')
on conflict (id) do update set
  full_name = excluded.full_name,
  employee_code = excluded.employee_code,
  position = excluded.position,
  role = 'admin',
  is_active = true;

-- Verify both profiles
select email, full_name, employee_code, position, role, is_active
from public.profiles
where lower(email) in (
  lower('johnluisaguilar81@gmail.com'),
  lower('denverracosta17@gmail.com')
)
order by employee_code;
