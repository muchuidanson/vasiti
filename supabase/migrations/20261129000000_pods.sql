-- Milestone 07: Pods (communities with group conversations).
--
-- Depends on 20261128180000 (profiles, set_updated_at). Additive only.
--
-- Access model (same as posts and activities)
--   * Clients never write these tables directly. Every change goes through the
--     security definer functions below, which always act as auth.uid().
--   * Pods are public (discoverable, open to join) or private (invitation only).
--     Private pods are invisible unless the caller is a member or has a pending
--     invite. Messages and member lists are readable by current members only,
--     in public and private pods alike.
--   * Roles: one owner, any number of admins and members. A pod holds at most
--     500 current members; a trigger enforces it under a lock on the pod row, so
--     concurrent joins cannot exceed it.
--   * Removing a member sets removed_at: access ends at once, and they cannot
--     rejoin a public pod on their own; an owner or admin can invite them back.
--   * Invites name a registered account by exact email. invite_to_pod() and
--     revoke_pod_invite() always return nothing, so callers cannot learn whether
--     an email has an account. Emails and user ids never leave the database;
--     members are identified by pod_members.id.
--   * Live updates: triggers broadcast {id, op} (no message text) on the private
--     Realtime topic 'pod:<pod_id>'; only current members may receive it.
--     Clients reload through get_pod_messages(), which checks membership again.
--   * Nothing is available to the anon role.

-- Tables ---------------------------------------------------------------------------
create table public.pods (
  id uuid primary key default gen_random_uuid(),
  name text not null
    check (char_length(name) between 3 and 60 and name !~ '^\s|\s$'),
  description text
    check (description is null
      or (char_length(description) between 1 and 500 and description !~ '^\s|\s$')),
  visibility text not null check (visibility in ('public', 'private')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index pods_public_recent_idx on public.pods (created_at desc, id desc)
  where visibility = 'public';

create trigger pods_set_updated_at
  before update on public.pods
  for each row execute function public.set_updated_at();

create table public.pod_members (
  id uuid primary key default gen_random_uuid(),
  pod_id uuid not null references public.pods (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  joined_at timestamptz not null default now(),
  removed_at timestamptz,
  constraint pod_members_one_row_per_user unique (pod_id, user_id),
  constraint pod_members_owner_not_removed check (role <> 'owner' or removed_at is null)
);

create unique index pod_members_one_owner_idx on public.pod_members (pod_id)
  where role = 'owner';
create index pod_members_current_idx on public.pod_members (pod_id)
  where removed_at is null;
create index pod_members_user_current_idx on public.pod_members (user_id)
  where removed_at is null;

create table public.pod_invites (
  id uuid primary key default gen_random_uuid(),
  pod_id uuid not null references public.pods (id) on delete cascade,
  invitee_id uuid not null references auth.users (id) on delete cascade,
  invited_by uuid references auth.users (id) on delete set null,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined', 'revoked')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint pod_invites_responded_consistent
    check ((status = 'pending') = (responded_at is null))
);

create unique index pod_invites_one_pending_idx on public.pod_invites (pod_id, invitee_id)
  where status = 'pending';
create index pod_invites_invitee_pending_idx on public.pod_invites (invitee_id, created_at desc)
  where status = 'pending';

create table public.pod_messages (
  id uuid primary key default gen_random_uuid(),
  pod_id uuid not null references public.pods (id) on delete cascade,
  author_id uuid not null references auth.users (id) on delete cascade,
  body text,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  deleted_by uuid references auth.users (id) on delete set null,
  constraint pod_messages_body_check check (
    (deleted_at is null and body is not null
      and char_length(body) between 1 and 2000 and body !~ '^\s|\s$')
    or (deleted_at is not null and body is null)
  )
);

create index pod_messages_recent_idx on public.pod_messages (pod_id, created_at desc, id desc);
create index pod_messages_author_id_idx on public.pod_messages (author_id);

-- Membership helpers ---------------------------------------------------------------
-- The caller's current role in a pod, or null.
create function public.pod_role(p_pod_id uuid, p_user_id uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select m.role from public.pod_members m
  where m.pod_id = p_pod_id and m.user_id = p_user_id and m.removed_at is null
$$;

-- Used by RLS and the Realtime policy; reveals only the caller's own membership.
create function public.is_pod_member(p_pod_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.pod_members m
    where m.pod_id = p_pod_id and m.user_id = auth.uid() and m.removed_at is null
  )
$$;

-- True when the Realtime topic is 'pod:<uuid>' and the caller is a current member.
create function public.can_receive_pod_topic(p_topic text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_topic is null
     or p_topic !~ '^pod:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
    return false;
  end if;
  return public.is_pod_member(substr(p_topic, 5)::uuid);
end;
$$;

create function public.pod_member_count(p_pod_id uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from public.pod_members m
  where m.pod_id = p_pod_id and m.removed_at is null
$$;

-- Lock order for every function that changes memberships or invites:
--   1. the pod row (select ... for no key update),
--   2. membership rows,
--   3. invite rows.
-- Taking the pod row first serialises all membership changes in a pod, so
-- overlapping operations queue instead of deadlocking. `for no key update`
-- does not block foreign-key checks, so message sends are not held up.

-- Size limit: 500 current members. Re-locks the pod row (a no-op when the
-- calling function already holds it) so the limit also holds for privileged
-- writes that bypass the functions.
create function public.pod_members_enforce_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.removed_at is not null then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.removed_at is null then
    return new;
  end if;
  perform 1 from public.pods where id = new.pod_id for no key update;
  if (select count(*) from public.pod_members m
      where m.pod_id = new.pod_id and m.removed_at is null and m.id <> new.id) >= 500 then
    raise exception 'pod_full' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger pod_members_enforce_limit
  before insert or update of removed_at on public.pod_members
  for each row execute function public.pod_members_enforce_limit();

-- RLS: direct reads are limited to the caller's own rows; columns that would
-- identify other users are never exposed.
alter table public.pods enable row level security;
alter table public.pod_members enable row level security;
alter table public.pod_invites enable row level security;
alter table public.pod_messages enable row level security;

create policy "Members can read their pods"
  on public.pods for select to authenticated
  using (public.is_pod_member(id));

create policy "Users can read their own memberships"
  on public.pod_members for select to authenticated
  using ((select auth.uid()) = user_id and removed_at is null);

create policy "Invitees can read their own invites"
  on public.pod_invites for select to authenticated
  using ((select auth.uid()) = invitee_id);

create policy "Members can read their own messages"
  on public.pod_messages for select to authenticated
  using ((select auth.uid()) = author_id and public.is_pod_member(pod_id));

revoke all on public.pods, public.pod_members, public.pod_invites, public.pod_messages
  from anon, authenticated;
grant select on public.pods, public.pod_members to authenticated;
grant select (id, pod_id, invitee_id, status, created_at, responded_at)
  on public.pod_invites to authenticated;
grant select (id, pod_id, author_id, body, created_at, deleted_at)
  on public.pod_messages to authenticated;

-- Validation -----------------------------------------------------------------------
create function public.pod_validate(
  p_name text,
  p_description text,
  out name text,
  out description text
)
language plpgsql
immutable
set search_path = ''
as $$
begin
  name := regexp_replace(coalesce(p_name, ''), '^\s+|\s+$', '', 'g');
  description := nullif(regexp_replace(coalesce(p_description, ''), '^\s+|\s+$', '', 'g'), '');
  if char_length(name) not between 3 and 60 then
    raise exception 'invalid_pod_name' using errcode = '22023';
  end if;
  if char_length(description) > 500 then
    raise exception 'pod_description_too_long' using errcode = '22023';
  end if;
end;
$$;

-- Pods -----------------------------------------------------------------------------
create function public.create_pod(p_name text, p_description text, p_visibility text)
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
  select * into v from public.pod_validate(p_name, p_description);
  if p_visibility is null or p_visibility not in ('public', 'private') then
    raise exception 'invalid_visibility' using errcode = '22023';
  end if;
  insert into public.pods (name, description, visibility)
  values (v.name, v.description, p_visibility)
  returning id into new_id;
  insert into public.pod_members (pod_id, user_id, role) values (new_id, uid, 'owner');
  return new_id;
end;
$$;

-- Owner or admin. Visibility is fixed at creation.
create function public.update_pod(p_pod_id uuid, p_name text, p_description text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  v record;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if public.pod_role(p_pod_id, uid) is null then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  if public.pod_role(p_pod_id, uid) not in ('owner', 'admin') then
    raise exception 'not_pod_admin' using errcode = '42501';
  end if;
  select * into v from public.pod_validate(p_name, p_description);
  update public.pods set name = v.name, description = v.description where id = p_pod_id;
end;
$$;

-- One pod the caller may see: public, a pod they belong to, or a private pod
-- they have a pending invite to. Returns no row otherwise.
create function public.get_pod(p_pod_id uuid)
returns table (
  id uuid,
  name text,
  description text,
  visibility text,
  member_count int,
  my_role text,
  has_pending_invite boolean,
  is_removed boolean,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (select auth.uid() as uid)
  select
    p.id, p.name, p.description, p.visibility,
    public.pod_member_count(p.id),
    public.pod_role(p.id, me.uid),
    exists (select 1 from public.pod_invites i
            where i.pod_id = p.id and i.invitee_id = me.uid and i.status = 'pending'),
    exists (select 1 from public.pod_members m
            where m.pod_id = p.id and m.user_id = me.uid and m.removed_at is not null),
    p.created_at
  from public.pods p, me
  where me.uid is not null
    and p.id = p_pod_id
    and (p.visibility = 'public'
      or public.pod_role(p.id, me.uid) is not null
      or exists (select 1 from public.pod_invites i
                 where i.pod_id = p.id and i.invitee_id = me.uid and i.status = 'pending'));
$$;

-- The caller's pods, most recently active first.
create function public.get_my_pods()
returns table (
  id uuid,
  name text,
  description text,
  visibility text,
  member_count int,
  my_role text,
  last_message_at timestamptz,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    p.id, p.name, p.description, p.visibility,
    public.pod_member_count(p.id),
    m.role,
    (select max(pm.created_at) from public.pod_messages pm where pm.pod_id = p.id),
    p.created_at
  from public.pod_members m
  join public.pods p on p.id = m.pod_id
  where m.user_id = auth.uid() and m.removed_at is null
  order by coalesce(
    (select max(pm.created_at) from public.pod_messages pm where pm.pod_id = p.id),
    m.joined_at) desc, p.id;
$$;

-- Public pods, newest first, optionally filtered by name. Keyset paging on
-- (created_at, id).
create function public.discover_pods(
  p_query text default null,
  p_before_created_at timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 20
)
returns table (
  id uuid,
  name text,
  description text,
  visibility text,
  member_count int,
  my_role text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  with q as (
    select nullif(replace(replace(replace(
      regexp_replace(coalesce(p_query, ''), '^\s+|\s+$', '', 'g'),
      '\', '\\'), '%', '\%'), '_', '\_'), '') as pattern
  )
  select
    p.id, p.name, p.description, p.visibility,
    public.pod_member_count(p.id),
    public.pod_role(p.id, auth.uid()),
    p.created_at
  from public.pods p, q
  where auth.uid() is not null
    and p.visibility = 'public'
    and (q.pattern is null or p.name ilike '%' || q.pattern || '%')
    and (p_before_created_at is null
      or (p.created_at, p.id) < (p_before_created_at, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid)))
  order by p.created_at desc, p.id desc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

-- Membership -----------------------------------------------------------------------
-- Public pods only. Idempotent for current members.
create function public.join_pod(p_pod_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  p public.pods;
  m public.pod_members;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into p from public.pods where id = p_pod_id for no key update;
  if not found or (p.visibility <> 'public' and public.pod_role(p_pod_id, uid) is null) then
    raise exception 'pod_not_found' using errcode = 'P0002';
  end if;
  select * into m from public.pod_members
  where pod_id = p_pod_id and user_id = uid for update;
  if found and m.removed_at is null then
    return;
  end if;
  if found then
    raise exception 'removed_from_pod' using errcode = '42501';
  end if;
  insert into public.pod_members (pod_id, user_id, role) values (p_pod_id, uid, 'member');
  update public.pod_invites set status = 'accepted', responded_at = now()
  where pod_id = p_pod_id and invitee_id = uid and status = 'pending';
end;
$$;

-- The owner cannot leave. Leaving deletes the membership row, so a former member
-- may join a public pod again (unlike a removed member).
create function public.leave_pod(p_pod_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  my_role text;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  perform 1 from public.pods where id = p_pod_id for no key update;
  my_role := public.pod_role(p_pod_id, uid);
  if my_role is null then
    return;
  end if;
  if my_role = 'owner' then
    raise exception 'owner_cannot_leave' using errcode = '42501';
  end if;
  delete from public.pod_members
  where pod_id = p_pod_id and user_id = uid and removed_at is null;
end;
$$;

-- Current members only. Owner first, then admins, then members by join date.
create function public.get_pod_members(p_pod_id uuid)
returns table (
  member_id uuid,
  display_name text,
  role text,
  joined_at timestamptz,
  is_me boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if not public.is_pod_member(p_pod_id) then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  return query
    select m.id, pr.display_name, m.role, m.joined_at, m.user_id = auth.uid()
    from public.pod_members m
    left join public.profiles pr on pr.id = m.user_id
    where m.pod_id = p_pod_id and m.removed_at is null
    order by case m.role when 'owner' then 0 when 'admin' then 1 else 2 end,
             m.joined_at, m.id;
end;
$$;

-- The owner removes admins or members; admins remove members. Nobody removes
-- themselves (use leave_pod) or the owner.
create function public.remove_pod_member(p_member_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  target public.pod_members;
  my_role text;
  target_pod uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  -- pod_id never changes, so it can be read before taking the pod lock.
  select pod_id into target_pod from public.pod_members where id = p_member_id;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  perform 1 from public.pods where id = target_pod for no key update;
  select * into target from public.pod_members
  where id = p_member_id and removed_at is null for update;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  my_role := public.pod_role(target.pod_id, uid);
  if my_role is null then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  if target.user_id = uid or target.role = 'owner'
     or my_role = 'member'
     or (my_role = 'admin' and target.role <> 'member') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  update public.pod_members set removed_at = now() where id = p_member_id;
end;
$$;

-- Owner only: promote a member to admin or demote an admin to member.
create function public.set_pod_member_role(p_member_id uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  target public.pod_members;
  my_role text;
  target_pod uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('admin', 'member') then
    raise exception 'invalid_role' using errcode = '22023';
  end if;
  -- pod_id never changes, so it can be read before taking the pod lock.
  select pod_id into target_pod from public.pod_members where id = p_member_id;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  perform 1 from public.pods where id = target_pod for no key update;
  select * into target from public.pod_members
  where id = p_member_id and removed_at is null for update;
  if not found then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  my_role := public.pod_role(target.pod_id, uid);
  if my_role is null then
    raise exception 'member_not_found' using errcode = 'P0002';
  end if;
  if my_role <> 'owner' or target.role = 'owner' then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  update public.pod_members set role = p_role where id = p_member_id;
end;
$$;

-- Invites --------------------------------------------------------------------------
-- The registered, confirmed account with exactly this email, or null.
create function public.pod_user_for_email(p_email text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select u.id from auth.users u
  where lower(u.email) = lower(regexp_replace(coalesce(p_email, ''), '^\s+|\s+$', '', 'g'))
    and u.email_confirmed_at is not null
  limit 1
$$;

create function public.pod_check_email(p_email text)
returns void
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_email is null or char_length(p_email) > 320
     or regexp_replace(p_email, '^\s+|\s+$', '', 'g') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'invalid_email' using errcode = '22023';
  end if;
end;
$$;

-- Owner or admin. Returns nothing whether or not the email has an account, is
-- already a member or already invited, so account existence is never revealed.
create function public.invite_to_pod(p_pod_id uuid, p_email text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  my_role text;
  invitee uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  perform 1 from public.pods where id = p_pod_id for no key update;
  my_role := public.pod_role(p_pod_id, uid);
  if my_role is null then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  if my_role not in ('owner', 'admin') then
    raise exception 'not_pod_admin' using errcode = '42501';
  end if;
  perform public.pod_check_email(p_email);

  invitee := public.pod_user_for_email(p_email);
  if invitee is null or invitee = uid or public.pod_role(p_pod_id, invitee) is not null then
    return;
  end if;
  insert into public.pod_invites (pod_id, invitee_id, invited_by)
  values (p_pod_id, invitee, uid)
  on conflict (pod_id, invitee_id) where status = 'pending' do nothing;
end;
$$;

-- Owner or admin. Cancels a pending invite by email; same generic result.
create function public.revoke_pod_invite(p_pod_id uuid, p_email text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  my_role text;
  invitee uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  perform 1 from public.pods where id = p_pod_id for no key update;
  my_role := public.pod_role(p_pod_id, uid);
  if my_role is null then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  if my_role not in ('owner', 'admin') then
    raise exception 'not_pod_admin' using errcode = '42501';
  end if;
  perform public.pod_check_email(p_email);

  invitee := public.pod_user_for_email(p_email);
  if invitee is null then
    return;
  end if;
  update public.pod_invites set status = 'revoked', responded_at = now()
  where pod_id = p_pod_id and invitee_id = invitee and status = 'pending';
end;
$$;

-- The caller's pending invites, newest first.
create function public.get_my_pod_invites()
returns table (
  invite_id uuid,
  pod_id uuid,
  pod_name text,
  pod_description text,
  visibility text,
  member_count int,
  invited_by_display_name text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    i.id, p.id, p.name, p.description, p.visibility,
    public.pod_member_count(p.id),
    pr.display_name,
    i.created_at
  from public.pod_invites i
  join public.pods p on p.id = i.pod_id
  left join public.profiles pr on pr.id = i.invited_by
  where i.invitee_id = auth.uid() and i.status = 'pending'
  order by i.created_at desc, i.id;
$$;

-- Accepting adds the caller as a member (also after an earlier removal). If the
-- pod is full the invite stays pending and 'pod_full' is raised.
create function public.respond_to_pod_invite(p_invite_id uuid, p_accept boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  inv_pod uuid;
  inv public.pod_invites;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  -- pod_id never changes, so it can be read before taking the pod lock.
  select pod_id into inv_pod from public.pod_invites
  where id = p_invite_id and invitee_id = uid;
  if not found then
    raise exception 'invite_not_found' using errcode = 'P0002';
  end if;
  perform 1 from public.pods where id = inv_pod for no key update;
  perform 1 from public.pod_members
  where pod_id = inv_pod and user_id = uid for update;
  select * into inv from public.pod_invites
  where id = p_invite_id and status = 'pending' for update;
  if not found then
    raise exception 'invite_not_found' using errcode = 'P0002';
  end if;
  if coalesce(p_accept, false) then
    insert into public.pod_members (pod_id, user_id, role)
    values (inv.pod_id, uid, 'member')
    on conflict (pod_id, user_id) do update
      set removed_at = null, role = 'member', joined_at = now()
      where public.pod_members.removed_at is not null;
  end if;
  update public.pod_invites
  set status = case when coalesce(p_accept, false) then 'accepted' else 'declined' end,
      responded_at = now()
  where id = p_invite_id;
end;
$$;

-- Messages -------------------------------------------------------------------------
-- Newest first, keyset paging on (created_at, id). With p_message_id, returns
-- just that message (used after a live update). Current members only.
create function public.get_pod_messages(
  p_pod_id uuid,
  p_before_created_at timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 50,
  p_message_id uuid default null
)
returns table (
  id uuid,
  body text,
  author_display_name text,
  is_mine boolean,
  is_deleted boolean,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if not public.is_pod_member(p_pod_id) then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  return query
    select
      pm.id,
      pm.body,
      case when pm.deleted_at is null then pr.display_name end,
      pm.author_id = auth.uid(),
      pm.deleted_at is not null,
      pm.created_at
    from public.pod_messages pm
    left join public.profiles pr on pr.id = pm.author_id
    where pm.pod_id = p_pod_id
      and (p_message_id is null or pm.id = p_message_id)
      and (p_before_created_at is null
        or (pm.created_at, pm.id) < (p_before_created_at, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid)))
    order by pm.created_at desc, pm.id desc
    limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$$;

create function public.send_pod_message(p_pod_id uuid, p_body text)
returns table (
  id uuid,
  body text,
  author_display_name text,
  is_mine boolean,
  is_deleted boolean,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  trimmed text := regexp_replace(coalesce(p_body, ''), '^\s+|\s+$', '', 'g');
  new_id uuid;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if not public.is_pod_member(p_pod_id) then
    raise exception 'not_pod_member' using errcode = '42501';
  end if;
  if char_length(trimmed) not between 1 and 2000 then
    raise exception 'invalid_message' using errcode = '22023';
  end if;
  insert into public.pod_messages (pod_id, author_id, body)
  values (p_pod_id, uid, trimmed)
  returning pod_messages.id into new_id;
  return query select * from public.get_pod_messages(p_pod_id, p_message_id => new_id);
end;
$$;

-- Authors delete their own messages; owners and admins delete any message in
-- their pod. Soft delete; idempotent.
create function public.delete_pod_message(p_message_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  msg public.pod_messages;
  my_role text;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select * into msg from public.pod_messages where id = p_message_id for update;
  if not found then
    raise exception 'message_not_found' using errcode = 'P0002';
  end if;
  my_role := public.pod_role(msg.pod_id, uid);
  if my_role is null then
    raise exception 'message_not_found' using errcode = 'P0002';
  end if;
  if msg.author_id <> uid and my_role not in ('owner', 'admin') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if msg.deleted_at is not null then
    return;
  end if;
  update public.pod_messages
  set body = null, deleted_at = now(), deleted_by = uid
  where id = p_message_id;
end;
$$;

-- Live updates ---------------------------------------------------------------------
create function public.broadcast_pod_message_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform realtime.send(
    jsonb_build_object('id', new.id, 'op', lower(tg_op)),
    'message_changed',
    'pod:' || new.pod_id,
    true
  );
  return null;
end;
$$;

create trigger pod_messages_broadcast
  after insert or update on public.pod_messages
  for each row execute function public.broadcast_pod_message_change();

create function public.broadcast_pod_members_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  row_pod uuid := coalesce(new.pod_id, old.pod_id);
begin
  perform realtime.send(
    jsonb_build_object('op', lower(tg_op)),
    'members_changed',
    'pod:' || row_pod,
    true
  );
  return null;
end;
$$;

create trigger pod_members_broadcast
  after insert or update or delete on public.pod_members
  for each row execute function public.broadcast_pod_members_change();

create policy "Pod members can receive pod updates"
  on realtime.messages for select to authenticated
  using (extension = 'broadcast' and public.can_receive_pod_topic(realtime.topic()));

-- Grants ---------------------------------------------------------------------------
revoke execute on function public.pod_role(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.pod_member_count(uuid) from public, anon, authenticated;
revoke execute on function public.pod_members_enforce_limit() from public, anon, authenticated;
revoke execute on function public.pod_validate(text, text) from public, anon, authenticated;
revoke execute on function public.pod_user_for_email(text) from public, anon, authenticated;
revoke execute on function public.pod_check_email(text) from public, anon, authenticated;
revoke execute on function public.broadcast_pod_message_change() from public, anon, authenticated;
revoke execute on function public.broadcast_pod_members_change() from public, anon, authenticated;

revoke execute on function public.is_pod_member(uuid) from public, anon;
revoke execute on function public.can_receive_pod_topic(text) from public, anon;
revoke execute on function public.create_pod(text, text, text) from public, anon;
revoke execute on function public.update_pod(uuid, text, text) from public, anon;
revoke execute on function public.get_pod(uuid) from public, anon;
revoke execute on function public.get_my_pods() from public, anon;
revoke execute on function public.discover_pods(text, timestamptz, uuid, int) from public, anon;
revoke execute on function public.join_pod(uuid) from public, anon;
revoke execute on function public.leave_pod(uuid) from public, anon;
revoke execute on function public.get_pod_members(uuid) from public, anon;
revoke execute on function public.remove_pod_member(uuid) from public, anon;
revoke execute on function public.set_pod_member_role(uuid, text) from public, anon;
revoke execute on function public.invite_to_pod(uuid, text) from public, anon;
revoke execute on function public.revoke_pod_invite(uuid, text) from public, anon;
revoke execute on function public.get_my_pod_invites() from public, anon;
revoke execute on function public.respond_to_pod_invite(uuid, boolean) from public, anon;
revoke execute on function public.get_pod_messages(uuid, timestamptz, uuid, int, uuid) from public, anon;
revoke execute on function public.send_pod_message(uuid, text) from public, anon;
revoke execute on function public.delete_pod_message(uuid) from public, anon;

grant execute on function public.is_pod_member(uuid) to authenticated;
grant execute on function public.can_receive_pod_topic(text) to authenticated;
grant execute on function public.create_pod(text, text, text) to authenticated;
grant execute on function public.update_pod(uuid, text, text) to authenticated;
grant execute on function public.get_pod(uuid) to authenticated;
grant execute on function public.get_my_pods() to authenticated;
grant execute on function public.discover_pods(text, timestamptz, uuid, int) to authenticated;
grant execute on function public.join_pod(uuid) to authenticated;
grant execute on function public.leave_pod(uuid) to authenticated;
grant execute on function public.get_pod_members(uuid) to authenticated;
grant execute on function public.remove_pod_member(uuid) to authenticated;
grant execute on function public.set_pod_member_role(uuid, text) to authenticated;
grant execute on function public.invite_to_pod(uuid, text) to authenticated;
grant execute on function public.revoke_pod_invite(uuid, text) to authenticated;
grant execute on function public.get_my_pod_invites() to authenticated;
grant execute on function public.respond_to_pod_invite(uuid, boolean) to authenticated;
grant execute on function public.get_pod_messages(uuid, timestamptz, uuid, int, uuid) to authenticated;
grant execute on function public.send_pod_message(uuid, text) to authenticated;
grant execute on function public.delete_pod_message(uuid) to authenticated;
