-- Run once in Supabase: SQL Editor -> New query -> Run.

create table if not exists profiles (
  id uuid primary key references auth.users on delete cascade,
  serial_no bigint generated always as identity unique,
  title text,
  first_name text not null,
  second_name text,
  surname text not null,                 -- surname or gotra
  email text, email2 text,
  profession text, designation text, org_name text, ministry text,
  off_address text, off_city text, off_state text, off_pin text,
  res_address text, res_city text, res_state text, res_pin text,
  perm_address text, perm_city text, perm_state text,
  tel_off text, tel_res text,
  mob1 text not null, mob2 text,
  father_name text,
  dob date,
  spouse jsonb,                          -- {name, profession, mobile}
  children jsonb not null default '[]',  -- [{name, age}]
  photo_url text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

alter table profiles enable row level security;

create policy "members read"  on profiles for select to authenticated using (true);
create policy "own insert"    on profiles for insert to authenticated with check (auth.uid() = id);
create policy "own update"    on profiles for update to authenticated using (auth.uid() = id);
create policy "own delete"    on profiles for delete to authenticated using (auth.uid() = id);

create index if not exists profiles_name_idx on profiles (lower(first_name), lower(surname));
create index if not exists profiles_state_idx on profiles (res_state);

-- Profile photos
insert into storage.buckets (id, name, public) values ('avatars', 'avatars', true)
  on conflict (id) do nothing;

create policy "avatar read"   on storage.objects for select using (bucket_id = 'avatars');
create policy "avatar insert" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
create policy "avatar update" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');
