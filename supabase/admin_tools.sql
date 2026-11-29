-- Run AFTER admin.sql. Adds announcements and lets admins replace member photos. Safe to run again.

create or replace function is_approved() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and status = 'approved')
$$;

create table if not exists announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null,
  pinned boolean not null default false,
  author_name text,
  created_at timestamptz not null default now()
);
alter table announcements enable row level security;

drop policy if exists "members read news" on announcements;
create policy "members read news" on announcements for select to authenticated
  using (is_approved() or is_admin());
drop policy if exists "admin insert news" on announcements;
create policy "admin insert news" on announcements for insert to authenticated with check (is_admin());
drop policy if exists "admin update news" on announcements;
create policy "admin update news" on announcements for update to authenticated using (is_admin());
drop policy if exists "admin delete news" on announcements;
create policy "admin delete news" on announcements for delete to authenticated using (is_admin());

-- Admins can set another member's photo when editing their profile.
drop policy if exists "avatar admin insert" on storage.objects;
create policy "avatar admin insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and is_admin());
drop policy if exists "avatar admin update" on storage.objects;
create policy "avatar admin update" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and is_admin());
