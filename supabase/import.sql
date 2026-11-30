-- Run AFTER admin_panel.sql. Lets admins import people from a CSV; each person then signs in with
-- their email and 10-digit mobile number (their first password). Safe to run again.

create extension if not exists pgcrypto with schema extensions;

-- People waiting to be claimed. email is stored lowercase.
create table if not exists member_import (
  email text primary key,
  mobile text not null,
  data jsonb not null,
  claimed_by uuid references auth.users on delete set null,
  claimed_at timestamptz,
  created_at timestamptz not null default now()
);
alter table member_import enable row level security;
drop policy if exists "admin manages imports" on member_import;
create policy "admin manages imports" on member_import for all to authenticated
  using (is_admin()) with check (is_admin());

-- The sign-in screen asks this (before the person has an account): is this email + mobile on the list?
create or replace function can_claim(p_email text, p_mobile text) returns boolean
language sql security definer stable set search_path = public as $$
  select exists (
    select 1 from member_import
    where email = lower(trim(p_email)) and mobile = p_mobile and claimed_by is null
  )
$$;
revoke all on function can_claim(text, text) from public;
grant execute on function can_claim(text, text) to anon, authenticated;

-- Allow the claim below to create an approved profile (the guard normally forces "pending").
create or replace function guard_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('app.bypass_guard', true), '') <> 'on'
     and auth.uid() is not null and not is_admin() then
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

-- Called by the app right after sign-in when the person has no profile yet.
-- It only works if the account's password really is the imported mobile number.
create or replace function claim_import() returns boolean
language plpgsql security definer set search_path = public, extensions as $$
declare
  u record;
  m record;
  d jsonb;
begin
  if auth.uid() is null then return false; end if;
  if exists (select 1 from profiles where id = auth.uid()) then return false; end if;

  select id, lower(email) as email, encrypted_password into u from auth.users where id = auth.uid();
  if not found then return false; end if;

  select * into m from member_import where email = u.email and claimed_by is null;
  if not found then return false; end if;

  if u.encrypted_password is null or u.encrypted_password <> crypt(m.mobile, u.encrypted_password) then
    return false;
  end if;

  d := m.data;
  perform set_config('app.bypass_guard', 'on', true);
  insert into profiles (
    id, title, first_name, second_name, surname, email, email2, profession, designation, org_name, ministry,
    off_address, off_city, off_state, off_pin, res_address, res_city, res_state, res_pin,
    perm_address, perm_city, perm_state, tel_off, tel_res, mob1, mob2, father_name, dob,
    spouse, children, photo_url, status
  ) values (
    u.id, nullif(d->>'title', ''), coalesce(d->>'first_name', ''), nullif(d->>'second_name', ''),
    coalesce(d->>'surname', ''), u.email, nullif(d->>'email2', ''), nullif(d->>'profession', ''),
    nullif(d->>'designation', ''), nullif(d->>'org_name', ''), nullif(d->>'ministry', ''),
    nullif(d->>'off_address', ''), nullif(d->>'off_city', ''), nullif(d->>'off_state', ''), nullif(d->>'off_pin', ''),
    nullif(d->>'res_address', ''), nullif(d->>'res_city', ''), nullif(d->>'res_state', ''), nullif(d->>'res_pin', ''),
    nullif(d->>'perm_address', ''), nullif(d->>'perm_city', ''), nullif(d->>'perm_state', ''),
    nullif(d->>'tel_off', ''), nullif(d->>'tel_res', ''), m.mobile, nullif(d->>'mob2', ''),
    nullif(d->>'father_name', ''), nullif(d->>'dob', '')::date,
    case when jsonb_typeof(d->'spouse') = 'object' then d->'spouse' else null end,
    case when jsonb_typeof(d->'children') = 'array' then d->'children' else '[]'::jsonb end,
    nullif(d->>'photo_url', ''), 'approved'
  );

  update member_import set claimed_by = u.id, claimed_at = now() where email = m.email;
  return true;
end $$;
revoke all on function claim_import() from public, anon;
grant execute on function claim_import() to authenticated;
