-- Milestone 04: Home feed posts with image/video attachments.
--
-- Identity model
--   * posts.author_id always holds the real author (auth.uid() at creation).
--   * Clients cannot read or write public.posts directly. They read the feed
--     through public.get_feed(), which never returns author_id and returns no
--     author name for anonymous posts, and they create posts through
--     public.create_post(), which sets author_id = auth.uid().
--   * Posts are immutable from the client: is_anonymous cannot be changed later.
--
-- Media model
--   * Private bucket "post-media"; files are served with short-lived signed URLs.
--   * Object paths are random ("<random>/<n>.<ext>") and never contain a user id.
--   * Signed-in users can read objects attached to a post; uploaders can also
--     read and delete their own files that are not attached yet.

-- Posts ------------------------------------------------------------------------
create table public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users (id) on delete cascade,
  body text check (body is null or (char_length(body) between 1 and 2000 and body = btrim(body))),
  is_anonymous boolean not null default false,
  -- Author's matched institution when posting (null if none). For future
  -- university-level features; not exposed by get_feed().
  institution_id uuid references public.institutions (id) on delete set null,
  created_at timestamptz not null default now()
);

create index posts_feed_idx on public.posts (created_at desc, id desc);
create index posts_author_id_idx on public.posts (author_id);
create index posts_institution_feed_idx on public.posts (institution_id, created_at desc)
  where institution_id is not null;

alter table public.posts enable row level security;

-- Authors may read their own rows (including anonymous ones). Everyone else
-- uses get_feed(). No insert/update/delete policies or grants.
create policy "Authors can read their own posts"
  on public.posts for select to authenticated
  using ((select auth.uid()) = author_id);

revoke all on public.posts from anon, authenticated;
grant select on public.posts to authenticated;

-- Post media -------------------------------------------------------------------
create table public.post_media (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete cascade,
  storage_path text not null unique,
  media_type text not null check (media_type in ('image', 'video')),
  mime_type text not null,
  size_bytes bigint not null check (size_bytes > 0),
  position smallint not null check (position between 0 and 3),
  created_at timestamptz not null default now(),
  unique (post_id, position)
);

alter table public.post_media enable row level security;

-- Contains no author information. Readable so storage policies can check
-- that an object belongs to a post.
create policy "Signed-in users can read post media"
  on public.post_media for select to authenticated using (true);

revoke all on public.post_media from anon, authenticated;
grant select on public.post_media to authenticated;

-- Storage ----------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'post-media',
  'post-media',
  false,
  52428800, -- 50 MB; images are limited to 10 MB by create_post()
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif',
        'video/mp4', 'video/quicktime', 'video/webm']
);

create policy "Signed-in users can upload post media"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'post-media' and array_length(storage.foldername(name), 1) = 1);

-- Attached media is readable by every signed-in user; unattached uploads only
-- by their uploader (needed for clean-up).
create policy "Signed-in users can read attached post media"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'post-media'
    and (
      exists (select 1 from public.post_media m where m.storage_path = name)
      or owner_id = (select auth.uid())::text
    )
  );

-- Lets uploaders clean up files that were never attached to a post.
create policy "Uploaders can delete unattached post media"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'post-media'
    and owner_id = (select auth.uid())::text
    and not exists (select 1 from public.post_media m where m.storage_path = name)
  );

-- create_post ------------------------------------------------------------------
-- p_media: [{"path": "<object name in post-media>"}, ...] in display order.
-- Errors are raised with stable messages the app maps to user-facing text.
create function public.create_post(
  p_body text,
  p_is_anonymous boolean default false,
  p_media jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  clean_body text := nullif(btrim(coalesce(p_body, '')), '');
  media_count int;
  new_post_id uuid;
  item record;
  obj record;
  mime text;
  size bigint;
begin
  if uid is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;

  if p_media is null or jsonb_typeof(p_media) <> 'array' then
    raise exception 'invalid_media' using errcode = '22023';
  end if;
  media_count := jsonb_array_length(p_media);

  if media_count > 4 then
    raise exception 'too_many_media' using errcode = '22023';
  end if;
  if clean_body is null and media_count = 0 then
    raise exception 'post_empty' using errcode = '22023';
  end if;
  if char_length(clean_body) > 2000 then
    raise exception 'post_too_long' using errcode = '22023';
  end if;

  insert into public.posts (author_id, body, is_anonymous, institution_id)
  values (
    uid,
    clean_body,
    coalesce(p_is_anonymous, false),
    (select p.institution_id from public.profiles p where p.id = uid)
  )
  returning id into new_post_id;

  for item in
    select value ->> 'path' as path, ordinality - 1 as position
    from jsonb_array_elements(p_media) with ordinality
  loop
    select o.metadata into obj
    from storage.objects o
    where o.bucket_id = 'post-media'
      and o.name = item.path
      and o.owner_id = uid::text;

    if not found then
      raise exception 'media_not_found' using errcode = '22023';
    end if;

    mime := lower(obj.metadata ->> 'mimetype');
    size := (obj.metadata ->> 'size')::bigint;

    if mime is null or size is null or size <= 0
       or not (mime like 'image/%' or mime like 'video/%') then
      raise exception 'invalid_media' using errcode = '22023';
    end if;
    if mime like 'image/%' and size > 10485760 then
      raise exception 'media_too_large' using errcode = '22023';
    end if;

    insert into public.post_media (post_id, storage_path, media_type, mime_type, size_bytes, position)
    values (
      new_post_id,
      item.path,
      case when mime like 'image/%' then 'image' else 'video' end,
      mime,
      size,
      item.position
    );
  end loop;

  return new_post_id;
exception
  when unique_violation then
    raise exception 'media_already_used' using errcode = '22023';
end;
$$;

-- get_feed ---------------------------------------------------------------------
-- Newest first, keyset pagination on (created_at, id). Never returns author_id.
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
  media jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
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
    )
  from public.posts p
  left join public.profiles pr on pr.id = p.author_id
  where auth.uid() is not null
    and (
      p_before_created_at is null
      or (p.created_at, p.id) < (p_before_created_at, coalesce(p_before_id, 'ffffffff-ffff-ffff-ffff-ffffffffffff'::uuid))
    )
  order by p.created_at desc, p.id desc
  limit least(greatest(coalesce(p_limit, 20), 1), 50);
$$;

revoke execute on function public.create_post(text, boolean, jsonb) from public, anon;
revoke execute on function public.get_feed(timestamptz, uuid, int) from public, anon;
grant execute on function public.create_post(text, boolean, jsonb) to authenticated;
grant execute on function public.get_feed(timestamptz, uuid, int) to authenticated;
