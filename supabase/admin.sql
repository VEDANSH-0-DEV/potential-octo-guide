-- Run AFTER schema.sql. Adds member approval and admin roles.
-- Safe to run again.

alter table profiles add column if not exists status text not null default 'approved'
  check (status in ('pending', 'approved', 'rejected'));
alter table profiles add column if not exists is_admin boolean not null default false;
-- Anyone who already has a profile stays approved; new sign-ups start as pending.
alter table profiles alter column status set default 'pending';

create or replace function is_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select coalesce((select is_admin from profiles where id = auth.uid()), false)
$$;

-- Members only see approved profiles (plus their own). Admins see everything.
drop policy if exists "members read" on profiles;
create policy "read approved, own or admin" on profiles for select to authenticated
  using (status = 'approved' or id = auth.uid() or is_admin());

create policy "admin update" on profiles for update to authenticated using (is_admin());

-- Stops members approving themselves or making themselves admin.
-- (auth.uid() is null in the SQL Editor, so you can still change these by hand.)
create or replace function guard_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not is_admin() then
    if tg_op = 'INSERT' then
      new.status := 'pending';
      new.is_admin := false;
    else
      new.status := old.status;
      new.is_admin := old.is_admin;
    end if;
  end if;
  return new;
end $$;

drop trigger if exists guard_profile on profiles;
create trigger guard_profile before insert or update on profiles
  for each row execute function guard_profile();

-- Make yourself the first admin (after you've saved your own profile in the app):
-- update profiles set is_admin = true, status = 'approved' where email = 'you@example.com';
