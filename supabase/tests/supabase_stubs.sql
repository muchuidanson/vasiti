-- Minimal stand-ins for the Supabase-managed roles and the auth/storage schemas,
-- so migrations can be tested on plain PostgreSQL (14+). Not a migration.
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
end;
$$;

create extension if not exists pgcrypto;
create schema auth;
create schema storage;
grant usage on schema auth, storage, public to anon, authenticated;

create table auth.users (
  id uuid primary key default gen_random_uuid(),
  email text,
  email_confirmed_at timestamptz,
  last_sign_in_at timestamptz,
  raw_user_meta_data jsonb default '{}',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;

create table storage.buckets (
  id text primary key, name text, public boolean,
  file_size_limit bigint, allowed_mime_types text[]
);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets (id),
  name text, owner_id text, metadata jsonb,
  unique (bucket_id, name)
);
create function storage.foldername(name text) returns text[] language plpgsql as $$
declare parts text[] := string_to_array(name, '/');
begin
  return parts[1 : array_length(parts, 1) - 1];
end;
$$;
alter table storage.objects enable row level security;
grant select, insert, delete on storage.objects to authenticated;
