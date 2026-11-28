-- Milestone 03: profile foundation + configurable institution email domains.
-- An email OTP proves inbox access only. A matching institution domain records
-- an institutional email, NOT verified student enrolment.

-- Institutions -----------------------------------------------------------------
create table public.institutions (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 200),
  created_at timestamptz not null default now()
);

create table public.institution_domains (
  domain text primary key
    check (domain = lower(domain) and domain ~ '^[a-z0-9-]+(\.[a-z0-9-]+)+$'),
  institution_id uuid not null references public.institutions (id) on delete cascade,
  include_subdomains boolean not null default false,
  created_at timestamptz not null default now()
);

create index institution_domains_institution_id_idx
  on public.institution_domains (institution_id);

alter table public.institutions enable row level security;
alter table public.institution_domains enable row level security;

-- Read-only for signed-in users. No insert/update/delete policies: managed by
-- admins via the dashboard / service role only.
create policy "Signed-in users can read institutions"
  on public.institutions for select to authenticated using (true);

create policy "Signed-in users can read institution domains"
  on public.institution_domains for select to authenticated using (true);

revoke insert, update, delete on public.institutions from anon, authenticated;
revoke insert, update, delete on public.institution_domains from anon, authenticated;

-- Profiles ---------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text check (display_name is null or char_length(display_name) between 1 and 50),
  institution_id uuid references public.institutions (id) on delete restrict,
  institution_email_verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_institution_consistent
    check ((institution_id is null) = (institution_email_verified_at is null))
);

create index profiles_institution_id_idx on public.profiles (institution_id);

alter table public.profiles enable row level security;

create policy "Users can read their own profile"
  on public.profiles for select to authenticated
  using ((select auth.uid()) = id);

create policy "Users can update their own profile"
  on public.profiles for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Rows are created by trigger; institution columns are server-managed.
revoke insert, update, delete on public.profiles from anon, authenticated;
grant update (display_name) on public.profiles to authenticated;

create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Domain matching -------------------------------------------------------------
create function public.institution_for_email(email text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  with e as (select lower(split_part(email, '@', 2)) as domain)
  select d.institution_id
  from public.institution_domains d, e
  where e.domain = d.domain
     or (d.include_subdomains and e.domain like '%.' || d.domain)
  order by (e.domain = d.domain) desc, length(d.domain) desc
  limit 1;
$$;

-- Keep profiles in sync with auth.users ----------------------------------------
create function public.sync_profile_from_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  matched uuid;
begin
  if new.email is not null and new.email_confirmed_at is not null then
    matched := public.institution_for_email(new.email);
  end if;

  insert into public.profiles (id, institution_id, institution_email_verified_at)
  values (new.id, matched, case when matched is not null then now() end)
  on conflict (id) do update set
    institution_id = excluded.institution_id,
    institution_email_verified_at = case
      when excluded.institution_id is null then null
      when public.profiles.institution_id = excluded.institution_id
        then public.profiles.institution_email_verified_at
      else excluded.institution_email_verified_at
    end;

  return new;
end;
$$;

revoke execute on function public.institution_for_email(text) from public, anon, authenticated;
revoke execute on function public.sync_profile_from_auth_user() from public, anon, authenticated;

create trigger on_auth_user_synced
  after insert or update of email, email_confirmed_at, last_sign_in_at on auth.users
  for each row execute function public.sync_profile_from_auth_user();

-- Backfill profiles for any users created before this migration.
insert into public.profiles (id)
select id from auth.users
on conflict (id) do nothing;
