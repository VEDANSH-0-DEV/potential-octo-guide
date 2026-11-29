-- Run AFTER admin_tools.sql. Adds: delete member, activity log, approval setting, last-admin protection.
-- Safe to run again.

-- Settings (admin-only). require_approval = true means new sign-ups wait for an admin.
create table if not exists app_settings (key text primary key, value jsonb not null);
insert into app_settings (key, value) values ('require_approval', 'true') on conflict (key) do nothing;
alter table app_settings enable row level security;
drop policy if exists "admin read settings" on app_settings;
create policy "admin read settings" on app_settings for select to authenticated using (is_admin());
drop policy if exists "admin write settings" on app_settings;
create policy "admin write settings" on app_settings for all to authenticated
  using (is_admin()) with check (is_admin());

-- Activity log (admin-only)
create table if not exists admin_log (
  id bigint generated always as identity primary key,
  admin_id uuid,
  admin_name text,
  action text not null,
  target text,
  created_at timestamptz not null default now()
);
alter table admin_log enable row level security;
drop policy if exists "admin read log" on admin_log;
create policy "admin read log" on admin_log for select to authenticated using (is_admin());
drop policy if exists "admin insert log" on admin_log;
create policy "admin insert log" on admin_log for insert to authenticated with check (is_admin());

-- Guard: members can't self-approve or self-promote; the last admin can't be demoted.
create or replace function guard_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not is_admin() then
    if tg_op = 'INSERT' then
      new.status := case
        when coalesce((select (value)::text = 'true' from app_settings where key = 'require_approval'), true)
        then 'pending' else 'approved' end;
      new.is_admin := false;
    else
      new.status := old.status;
      new.is_admin := old.is_admin;
    end if;
  end if;
  if tg_op = 'UPDATE' and old.is_admin and not new.is_admin then
    if not exists (select 1 from profiles where is_admin and id <> old.id) then
      raise exception 'There must be at least one admin.';
    end if;
  end if;
  return new;
end $$;

-- Permanently delete a member (their login and profile). Admins only.
create or replace function delete_member(target uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only.'; end if;
  if target = auth.uid() then raise exception 'You can''t delete your own account from the admin panel.'; end if;
  if coalesce((select is_admin from profiles where id = target), false)
     and (select count(*) from profiles where is_admin) <= 1 then
    raise exception 'There must be at least one admin.';
  end if;
  delete from auth.users where id = target;  -- the profile row goes with it (on delete cascade)
end $$;
revoke all on function delete_member(uuid) from public, anon;
grant execute on function delete_member(uuid) to authenticated;

-- Admins can remove a deleted member's photo.
drop policy if exists "avatar admin delete" on storage.objects;
create policy "avatar admin delete" on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and is_admin());
