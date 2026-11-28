-- Milestone 05: post votes, comments and one level of replies.
--
-- Depends on 20261128180000 (profiles, set_updated_at) and 20261128200000 (posts,
-- get_feed). Additive except for get_feed(), which is replaced to add engagement
-- columns; it still never returns author_id.
--
-- Access model (same as posts)
--   * Clients never write these tables directly. Votes and comments are changed
--     only through the security definer functions below, which always use
--     auth.uid() as the actor.
--   * Clients may select only their own votes/comments directly. Everyone else's
--     engagement is read through get_feed() (counts) and get_post_comments()
--     (comment text + display name, never author_id or email).
--   * Nothing is available to the anon role.
--   * Counts are computed with indexed aggregates; there are no counter columns.

-- Votes --------------------------------------------------------------------------
create table public.post_votes (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  value smallint not null check (value in (-1, 1)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint post_votes_one_per_user unique (post_id, user_id)
);

create index post_votes_user_id_idx on public.post_votes (user_id);

create trigger post_votes_set_updated_at
  before update on public.post_votes
  for each row execute function public.set_updated_at();

alter table public.post_votes enable row level security;

create policy "Users can read their own votes"
  on public.post_votes for select to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.post_votes from anon, authenticated;
grant select on public.post_votes to authenticated;

-- Comments -----------------------------------------------------------------------
-- Deleting a comment is a soft delete (body cleared, deleted_at set) so replies
-- written by other students are kept. Deleted comments are hidden unless they
-- still have visible replies, in which case they show as "deleted".
create table public.post_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  author_id uuid not null references auth.users (id) on delete cascade,
  parent_comment_id uuid,
  body text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint post_comments_id_post_key unique (id, post_id),
  -- A reply must belong to the same post as its parent.
  constraint post_comments_parent_same_post
    foreign key (parent_comment_id, post_id)
    references public.post_comments (id, post_id) on delete cascade,
  constraint post_comments_not_own_parent
    check (parent_comment_id is null or parent_comment_id <> id),
  constraint post_comments_body_check check (
    (deleted_at is null and body is not null
      and char_length(body) between 1 and 1000 and body !~ '^\s|\s$')
    or (deleted_at is not null and body is null)
  )
);

create index post_comments_top_level_idx on public.post_comments (post_id, created_at, id)
  where parent_comment_id is null;
create index post_comments_replies_idx on public.post_comments (parent_comment_id, created_at, id)
  where parent_comment_id is not null;
create index post_comments_live_count_idx on public.post_comments (post_id)
  where deleted_at is null;
create index post_comments_author_id_idx on public.post_comments (author_id);

-- Only one level of replies: a reply's parent must be a top-level comment, and a
-- comment that has replies cannot itself become a reply.
create function public.post_comments_enforce_depth()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.parent_comment_id is not null then
    if exists (
      select 1 from public.post_comments c
      where c.id = new.parent_comment_id and c.parent_comment_id is not null
    ) then
      raise exception 'reply_to_reply' using errcode = '23514';
    end if;
    if tg_op = 'UPDATE' and exists (
      select 1 from public.post_comments c where c.parent_comment_id = new.id
    ) then
      raise exception 'reply_to_reply' using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

create trigger post_comments_enforce_depth
  before insert or update of parent_comment_id on public.post_comments
  for each row execute function public.post_comments_enforce_depth();

create trigger post_comments_set_updated_at
  before update on public.post_comments
  for each row execute function public.set_updated_at();

revoke execute on function public.post_comments_enforce_depth() from public, anon, authenticated;

alter table public.post_comments enable row level security;

create policy "Authors can read their own comments"
  on public.post_comments for select to authenticated
  using ((select auth.uid()) = author_id);

revoke all on public.post_comments from anon, authenticated;
grant select on public.post_comments to authenticated;

-- set_post_vote ----------------------------------------------------------------
-- p_value: 1 (upvote), -1 (downvote) or 0 (remove). Idempotent, so repeated or
-- retried calls cannot double-count. Returns the post's totals after the change.
create function public.set_post_vote(p_post_id uuid, p_value int)
returns table (upvotes int, downvotes int, score int, my_vote int)
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_value is null or p_value not in (-1, 0, 1) then
    raise exception 'invalid_vote' using errcode = '22023';
  end if;
  if not exists (select 1 from public.posts p where p.id = p_post_id) then
    raise exception 'post_not_found' using errcode = 'P0002';
  end if;

  if p_value = 0 then
    delete from public.post_votes v where v.post_id = p_post_id and v.user_id = uid;
  else
    insert into public.post_votes as v (post_id, user_id, value)
    values (p_post_id, uid, p_value)
    on conflict (post_id, user_id) do update
      set value = excluded.value
      where v.value <> excluded.value;
  end if;

  return query
  select
    (count(*) filter (where v.value = 1))::int,
    (count(*) filter (where v.value = -1))::int,
    coalesce(sum(v.value), 0)::int,
    coalesce(max(v.value) filter (where v.user_id = uid), 0)::int
  from public.post_votes v
  where v.post_id = p_post_id;
exception
  when foreign_key_violation then
    raise exception 'post_not_found' using errcode = 'P0002';
end;
$$;

-- get_post_comments --------------------------------------------------------------
-- Oldest first. Paginates top-level comments by (created_at, id) and returns each
-- page's visible replies with it. Never returns author_id.
create function public.get_post_comments(
  p_post_id uuid,
  p_after_created_at timestamptz default null,
  p_after_id uuid default null,
  p_limit int default 20
)
returns table (
  id uuid,
  post_id uuid,
  parent_comment_id uuid,
  body text,
  created_at timestamptz,
  author_display_name text,
  is_mine boolean,
  is_deleted boolean
)
language sql
stable
security definer
set search_path = ''
as $$
  with top as (
    select c.*
    from public.post_comments c
    where auth.uid() is not null
      and c.post_id = p_post_id
      and c.parent_comment_id is null
      and (
        p_after_created_at is null
        or (c.created_at, c.id) > (p_after_created_at, coalesce(p_after_id, '00000000-0000-0000-0000-000000000000'::uuid))
      )
      and (
        c.deleted_at is null
        or exists (
          select 1 from public.post_comments r
          where r.parent_comment_id = c.id and r.deleted_at is null
        )
      )
    order by c.created_at, c.id
    limit least(greatest(coalesce(p_limit, 20), 1), 50)
  ),
  thread as (
    select t.*, 0 as depth from top t
    union all
    select r.*, 1 as depth
    from public.post_comments r
    join top t on r.parent_comment_id = t.id
    where r.deleted_at is null
  )
  select
    x.id,
    x.post_id,
    x.parent_comment_id,
    x.body,
    x.created_at,
    case when x.deleted_at is null then pr.display_name end,
    x.deleted_at is null and x.author_id = auth.uid(),
    x.deleted_at is not null
  from thread x
  left join public.profiles pr on pr.id = x.author_id
  order by x.depth, x.created_at, x.id;
$$;

-- add_post_comment ---------------------------------------------------------------
-- Creates a comment (or a reply when p_parent_comment_id is set) as auth.uid().
-- Returns the new row in the get_post_comments() shape.
create function public.add_post_comment(
  p_post_id uuid,
  p_body text,
  p_parent_comment_id uuid default null
)
returns table (
  id uuid,
  post_id uuid,
  parent_comment_id uuid,
  body text,
  created_at timestamptz,
  author_display_name text,
  is_mine boolean,
  is_deleted boolean
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  clean_body text := regexp_replace(coalesce(p_body, ''), '^\s+|\s+$', '', 'g');
  parent record;
  new_row public.post_comments;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if clean_body = '' then
    raise exception 'comment_empty' using errcode = '22023';
  end if;
  if char_length(clean_body) > 1000 then
    raise exception 'comment_too_long' using errcode = '22023';
  end if;
  if not exists (select 1 from public.posts p where p.id = p_post_id) then
    raise exception 'post_not_found' using errcode = 'P0002';
  end if;

  if p_parent_comment_id is not null then
    select c.post_id, c.parent_comment_id, c.deleted_at into parent
    from public.post_comments c
    where c.id = p_parent_comment_id;

    if not found or parent.deleted_at is not null then
      raise exception 'comment_not_found' using errcode = 'P0002';
    end if;
    if parent.post_id <> p_post_id then
      raise exception 'invalid_parent' using errcode = '22023';
    end if;
    if parent.parent_comment_id is not null then
      raise exception 'reply_to_reply' using errcode = '23514';
    end if;
  end if;

  insert into public.post_comments (post_id, author_id, parent_comment_id, body)
  values (p_post_id, uid, p_parent_comment_id, clean_body)
  returning * into new_row;

  return query
  select
    new_row.id,
    new_row.post_id,
    new_row.parent_comment_id,
    new_row.body,
    new_row.created_at,
    (select pr.display_name from public.profiles pr where pr.id = uid),
    true,
    false;
exception
  when foreign_key_violation then
    raise exception 'post_not_found' using errcode = 'P0002';
end;
$$;

-- delete_post_comment --------------------------------------------------------------
-- Authors can delete their own comments and replies (soft delete).
create function public.delete_post_comment(p_comment_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  update public.post_comments c
  set body = null, deleted_at = now()
  where c.id = p_comment_id and c.author_id = uid and c.deleted_at is null;

  if not found then
    if exists (
      select 1 from public.post_comments c
      where c.id = p_comment_id and c.deleted_at is null
    ) then
      raise exception 'not_comment_author' using errcode = '42501';
    end if;
    raise exception 'comment_not_found' using errcode = 'P0002';
  end if;
end;
$$;

-- get_feed (replaces the M04 version) ------------------------------------------------
-- Same paging and privacy rules as M04, plus engagement totals and the caller's
-- vote. Counts come from one aggregate per page row (no per-post client requests).
drop function public.get_feed(timestamptz, uuid, int);

create function public.get_feed(
  p_before_created_at timestamptz default null,
  p_before_id uuid default null,
  p_limit int default 20
)
returns table (
  id uuid,
  body text,
  is_anonymous boolean,
  created_at timestamptz,
  author_display_name text,
  is_mine boolean,
  media jsonb,
  upvotes int,
  downvotes int,
  score int,
  my_vote int,
  comment_count int
)
language sql
stable
security definer
set search_path = ''
as $$
  with page as (
    select p.*
    from public.posts p
    where auth.uid() is not null
      and (
        p_before_created_at is null
        or (p.created_at, p.id) < (p_before_created_at, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid))
      )
    order by p.created_at desc, p.id desc
    limit least(greatest(coalesce(p_limit, 20), 1), 50)
  )
  select
    p.id,
    p.body,
    p.is_anonymous,
    p.created_at,
    case when p.is_anonymous then null else pr.display_name end,
    p.author_id = auth.uid(),
    coalesce(
      (
        select jsonb_agg(
          jsonb_build_object('path', m.storage_path, 'type', m.media_type, 'mime', m.mime_type)
          order by m.position
        )
        from public.post_media m
        where m.post_id = p.id
      ),
      '[]'::jsonb
    ),
    v.upvotes,
    v.downvotes,
    v.upvotes - v.downvotes,
    v.my_vote,
    c.comment_count
  from page p
  left join public.profiles pr on pr.id = p.author_id
  cross join lateral (
    select
      (count(*) filter (where pv.value = 1))::int as upvotes,
      (count(*) filter (where pv.value = -1))::int as downvotes,
      coalesce(max(pv.value) filter (where pv.user_id = auth.uid()), 0)::int as my_vote
    from public.post_votes pv
    where pv.post_id = p.id
  ) v
  cross join lateral (
    select count(*)::int as comment_count
    from public.post_comments pc
    where pc.post_id = p.id and pc.deleted_at is null
  ) c
  order by p.created_at desc, p.id desc;
$$;

revoke execute on function public.get_feed(timestamptz, uuid, int) from public, anon;
revoke execute on function public.set_post_vote(uuid, int) from public, anon;
revoke execute on function public.get_post_comments(uuid, timestamptz, uuid, int) from public, anon;
revoke execute on function public.add_post_comment(uuid, text, uuid) from public, anon;
revoke execute on function public.delete_post_comment(uuid) from public, anon;
grant execute on function public.get_feed(timestamptz, uuid, int) to authenticated;
grant execute on function public.set_post_vote(uuid, int) to authenticated;
grant execute on function public.get_post_comments(uuid, timestamptz, uuid, int) to authenticated;
grant execute on function public.add_post_comment(uuid, text, uuid) to authenticated;
grant execute on function public.delete_post_comment(uuid) to authenticated;
