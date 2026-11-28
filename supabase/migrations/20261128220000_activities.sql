-- Milestone 06: activities on the Around You map.
--
-- Depends on 20261128180000 (profiles, set_updated_at). Additive only.
--
-- Access model (same as posts)
--   * Clients never write activities directly. create_activity(),
--     update_activity() and cancel_activity() act as auth.uid().
--   * Hosts may select their own rows directly. Everyone reads activities
--     through get_activities_in_bounds() / get_activity(), which return the host's
--     display name and is_mine, never host_id.
--   * Only activity coordinates are stored. Nothing here stores user locations.
--   * Live updates: a trigger broadcasts {id, op} on the private Realtime topic
--     'activities'; only signed-in users may receive it (realtime.messages RLS).
--     Clients then reload through the functions above.
--   * Nothing is available to the anon role.

create table public.activities (
  id uuid primary key default gen_random_uuid(),
  host_id uuid not null references auth.users (id) on delete cascade,
  title text not null
    check (char_length(title) between 3 and 80 and title !~ '^\s|\s$'),
  description text
    check (description is null
      or (char_length(description) between 1 and 1000 and description !~ '^\s|\s$')),
  category text not null default 'other'
    check (category in ('social', 'study', 'sports', 'food', 'music', 'other')),
  place_name text
    check (place_name is null
      or (char_length(place_name) between 1 and 120 and place_name !~ '^\s|\s$')),
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  starts_at timestamptz not null,
  -- Always set: create_activity() uses starts_at + 3 hours when none is given.
  ends_at timestamptz not null,
  status text not null default 'active' check (status in ('active', 'cancelled')),
  cancelled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint activities_time_range
    check (ends_at > starts_at and ends_at <= starts_at + interval '168 hours'),
  constraint activities_cancelled_consistent
    check ((status = 'cancelled') = (cancelled_at is not null))
);

-- Map-bounds queries: latitude range scan, longitude filtered from the index.
create index activities_map_idx on public.activities (latitude, longitude)
  where status = 'active';
create index activities_active_ends_idx on public.activities (ends_at)
  where status = 'active';
create index activities_host_id_idx on public.activities (host_id);

create trigger activities_set_updated_at
  before update on public.activities
  for each row execute function public.set_updated_at();

alter table public.activities enable row level security;

create policy "Hosts can read their own activities"
  on public.activities for select to authenticated
  using ((select auth.uid()) = host_id);

revoke all on public.activities from anon, authenticated;
grant select on public.activities to authenticated;

-- Lifecycle ------------------------------------------------------------------------
create function public.activity_phase(p_status text, p_starts_at timestamptz, p_ends_at timestamptz)
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when p_status = 'cancelled' then 'cancelled'
    when now() >= p_ends_at then 'ended'
    when now() >= p_starts_at then 'live'
    else 'upcoming'
  end
$$;

-- Validation shared by create and update. Returns the trimmed values.
create function public.activity_validate(
  p_title text,
  p_description text,
  p_category text,
  p_place_name text,
  p_latitude double precision,
  p_longitude double precision,
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_check_start boolean,
  out title text,
  out description text,
  out category text,
  out place_name text,
  out ends_at timestamptz
)
language plpgsql
stable
set search_path = ''
as $$
begin
  title := regexp_replace(coalesce(p_title, ''), '^\s+|\s+$', '', 'g');
  description := nullif(regexp_replace(coalesce(p_description, ''), '^\s+|\s+$', '', 'g'), '');
  place_name := nullif(regexp_replace(coalesce(p_place_name, ''), '^\s+|\s+$', '', 'g'), '');
  category := coalesce(nullif(p_category, ''), 'other');

  if char_length(title) not between 3 and 80 then
    raise exception 'invalid_title' using errcode = '22023';
  end if;
  if char_length(description) > 1000 then
    raise exception 'description_too_long' using errcode = '22023';
  end if;
  if char_length(place_name) > 120 then
    raise exception 'place_name_too_long' using errcode = '22023';
  end if;
  if category not in ('social', 'study', 'sports', 'food', 'music', 'other') then
    raise exception 'invalid_category' using errcode = '22023';
  end if;
  if p_latitude is null or p_longitude is null
     or p_latitude = 'NaN' or p_longitude = 'NaN'
     or p_latitude not between -90 and 90
     or p_longitude not between -180 and 180 then
    raise exception 'invalid_coordinates' using errcode = '22023';
  end if;
  if p_starts_at is null
     or p_starts_at > now() + interval '365 days'
     or (p_check_start and p_starts_at < now() - interval '1 hour') then
    raise exception 'invalid_start_time' using errcode = '22023';
  end if;

  ends_at := coalesce(p_ends_at, p_starts_at + interval '3 hours');
  if ends_at <= p_starts_at
     or ends_at > p_starts_at + interval '168 hours'
     or ends_at <= now() then
    raise exception 'invalid_end_time' using errcode = '22023';
  end if;
end;
$$;

revoke execute on function public.activity_validate(text, text, text, text, double precision, double precision, timestamptz, timestamptz, boolean)
  from public, anon, authenticated;

-- create_activity ------------------------------------------------------------------
create function public.create_activity(
  p_title text,
  p_description text,
  p_category text,
  p_place_name text,
  p_latitude double precision,
  p_longitude double precision,
  p_starts_at timestamptz,
  p_ends_at timestamptz default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  v record;
  new_id uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into v from public.activity_validate(
    p_title, p_description, p_category, p_place_name,
    p_latitude, p_longitude, p_starts_at, p_ends_at, true);

  insert into public.activities (
    host_id, title, description, category, place_name,
    latitude, longitude, starts_at, ends_at)
  values (
    uid, v.title, v.description, v.category, v.place_name,
    p_latitude, p_longitude, p_starts_at, v.ends_at)
  returning id into new_id;
  return new_id;
end;
$$;

-- update_activity ------------------------------------------------------------------
-- Host only, while the activity is not cancelled or ended. A changed start time
-- must not be in the past; an unchanged one may (the activity may be live).
create function public.update_activity(
  p_activity_id uuid,
  p_title text,
  p_description text,
  p_category text,
  p_place_name text,
  p_latitude double precision,
  p_longitude double precision,
  p_starts_at timestamptz,
  p_ends_at timestamptz default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  a public.activities;
  v record;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into a from public.activities where id = p_activity_id for update;
  if not found then
    raise exception 'activity_not_found' using errcode = 'P0002';
  end if;
  if a.host_id <> uid then
    raise exception 'not_activity_host' using errcode = '42501';
  end if;
  if a.status = 'cancelled' then
    raise exception 'activity_cancelled' using errcode = '22023';
  end if;
  if now() >= a.ends_at then
    raise exception 'activity_ended' using errcode = '22023';
  end if;

  select * into v from public.activity_validate(
    p_title, p_description, p_category, p_place_name,
    p_latitude, p_longitude, p_starts_at, p_ends_at,
    p_starts_at is distinct from a.starts_at);

  update public.activities set
    title = v.title,
    description = v.description,
    category = v.category,
    place_name = v.place_name,
    latitude = p_latitude,
    longitude = p_longitude,
    starts_at = p_starts_at,
    ends_at = v.ends_at
  where id = p_activity_id;
end;
$$;

-- cancel_activity ------------------------------------------------------------------
create function public.cancel_activity(p_activity_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  a public.activities;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into a from public.activities where id = p_activity_id for update;
  if not found then
    raise exception 'activity_not_found' using errcode = 'P0002';
  end if;
  if a.host_id <> uid then
    raise exception 'not_activity_host' using errcode = '42501';
  end if;
  if a.status = 'cancelled' then
    return;
  end if;
  if now() >= a.ends_at then
    raise exception 'activity_ended' using errcode = '22023';
  end if;
  update public.activities
  set status = 'cancelled', cancelled_at = now()
  where id = p_activity_id;
end;
$$;

-- Reads ----------------------------------------------------------------------------
-- Upcoming and live activities inside the box, nearest to the centre first (or
-- soonest first without a centre). min_lng > max_lng means the box crosses the
-- antimeridian.
create function public.get_activities_in_bounds(
  p_min_lat double precision,
  p_min_lng double precision,
  p_max_lat double precision,
  p_max_lng double precision,
  p_center_lat double precision default null,
  p_center_lng double precision default null,
  p_limit int default 100
)
returns table (
  id uuid,
  title text,
  description text,
  category text,
  place_name text,
  latitude double precision,
  longitude double precision,
  starts_at timestamptz,
  ends_at timestamptz,
  phase text,
  host_display_name text,
  is_mine boolean,
  distance_m double precision
)
language sql
stable
security definer
set search_path = ''
as $$
  with found as (
    select
      a.*,
      case when p_center_lat is null or p_center_lng is null then null
      else 2 * 6371000 * asin(sqrt(least(1,
        power(sin(radians(a.latitude - p_center_lat) / 2), 2)
        + cos(radians(p_center_lat)) * cos(radians(a.latitude))
          * power(sin(radians(a.longitude - p_center_lng) / 2), 2))))
      end as distance_m
    from public.activities a
    where auth.uid() is not null
      and a.status = 'active'
      and a.ends_at > now()
      and a.latitude between p_min_lat and p_max_lat
      and (
        (p_min_lng <= p_max_lng and a.longitude between p_min_lng and p_max_lng)
        or (p_min_lng > p_max_lng and (a.longitude >= p_min_lng or a.longitude <= p_max_lng))
      )
  )
  select
    f.id, f.title, f.description, f.category, f.place_name,
    f.latitude, f.longitude, f.starts_at, f.ends_at,
    public.activity_phase(f.status, f.starts_at, f.ends_at),
    pr.display_name,
    f.host_id = auth.uid(),
    f.distance_m
  from found f
  left join public.profiles pr on pr.id = f.host_id
  order by f.distance_m nulls last, f.starts_at, f.id
  limit least(greatest(coalesce(p_limit, 100), 1), 200);
$$;

-- Any single activity, including ended and cancelled ones (for the details screen).
create function public.get_activity(p_activity_id uuid)
returns table (
  id uuid,
  title text,
  description text,
  category text,
  place_name text,
  latitude double precision,
  longitude double precision,
  starts_at timestamptz,
  ends_at timestamptz,
  phase text,
  host_display_name text,
  is_mine boolean,
  distance_m double precision
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    a.id, a.title, a.description, a.category, a.place_name,
    a.latitude, a.longitude, a.starts_at, a.ends_at,
    public.activity_phase(a.status, a.starts_at, a.ends_at),
    pr.display_name,
    a.host_id = auth.uid(),
    null::double precision
  from public.activities a
  left join public.profiles pr on pr.id = a.host_id
  where auth.uid() is not null and a.id = p_activity_id;
$$;

-- Live updates ---------------------------------------------------------------------
create function public.broadcast_activity_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform realtime.send(
    jsonb_build_object('id', new.id, 'op', lower(tg_op)),
    'activity_changed',
    'activities',
    true
  );
  return null;
end;
$$;

create trigger activities_broadcast
  after insert or update on public.activities
  for each row execute function public.broadcast_activity_change();

create policy "Signed-in users can receive activity updates"
  on realtime.messages for select to authenticated
  using (realtime.topic() = 'activities' and extension = 'broadcast');

-- Grants ---------------------------------------------------------------------------
revoke execute on function public.activity_phase(text, timestamptz, timestamptz) from public, anon;
revoke execute on function public.broadcast_activity_change() from public, anon, authenticated;
revoke execute on function public.create_activity(text, text, text, text, double precision, double precision, timestamptz, timestamptz) from public, anon;
revoke execute on function public.update_activity(uuid, text, text, text, text, double precision, double precision, timestamptz, timestamptz) from public, anon;
revoke execute on function public.cancel_activity(uuid) from public, anon;
revoke execute on function public.get_activities_in_bounds(double precision, double precision, double precision, double precision, double precision, double precision, int) from public, anon;
revoke execute on function public.get_activity(uuid) from public, anon;
grant execute on function public.activity_phase(text, timestamptz, timestamptz) to authenticated;
grant execute on function public.create_activity(text, text, text, text, double precision, double precision, timestamptz, timestamptz) to authenticated;
grant execute on function public.update_activity(uuid, text, text, text, text, double precision, double precision, timestamptz, timestamptz) to authenticated;
grant execute on function public.cancel_activity(uuid) to authenticated;
grant execute on function public.get_activities_in_bounds(double precision, double precision, double precision, double precision, double precision, double precision, int) to authenticated;
grant execute on function public.get_activity(uuid) to authenticated;
