# Database Schema

Backend: Supabase (PostgreSQL), project `ziobbznlpmyuiqwpltek`.
Tables below are defined in `supabase/migrations/20261128180000_profiles_and_institutions.sql`
(Milestone 03) and `20261128190000_drop_legacy_new_user_trigger.sql`. Both are
applied to the project. Signed-out (`anon`) clients have no access to any table.

## Conventions
- All schema changes are SQL migrations in `supabase/migrations/`, created with
  the Supabase CLI (`supabase migration new <name>`), and reviewed in PRs.
- Tables in `public` schema, `snake_case`, plural names.
- Primary keys `uuid` (`gen_random_uuid()`); user-owned rows reference
  `auth.users(id)`.
- `created_at timestamptz not null default now()`; `updated_at` where mutable.

## Row Level Security (RLS) requirements
These are mandatory for every table reachable by the client:

1. `alter table ... enable row level security;` on **every** table in an exposed
   schema, in the same migration that creates the table.
2. Default deny: no policy means no access. Add explicit policies per operation
   (`select`, `insert`, `update`, `delete`).
3. Ownership checks use `auth.uid()`, e.g.
   `using (author_id = auth.uid())` / `with check (author_id = auth.uid())`.
4. Anonymous posts must still store the real author for moderation and RLS,
   but the author must never be returned to other users (expose via a view or
   RPC that omits the author column; exact visibility rules are an open question).
5. Group-scoped data (Pods) must check membership in policies.
6. Location data (Around You) must be limited to what the user consented to share.
7. Storage buckets need policies equivalent to their tables.
8. The service-role key bypasses RLS; it is used only in Edge Functions or
   trusted tooling, never in the Flutter app.
9. Every policy change should be tested (e.g. with pgTAP or SQL tests) before release.

## Tables

### `public.institutions`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | `gen_random_uuid()` |
| `name` | text | 1–200 chars |
| `created_at` | timestamptz | |

RLS: `select` for `authenticated`. No client writes (admins use the dashboard or service role).

### `public.institution_domains`
| Column | Type | Notes |
| --- | --- | --- |
| `domain` | text PK | lowercase, e.g. `students.ku.ac.ke` |
| `institution_id` | uuid FK → `institutions` | cascade delete |
| `include_subdomains` | boolean | `true` also matches `*.domain` |
| `created_at` | timestamptz | |

RLS: `select` for `authenticated`. No client writes.

### `public.profiles`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK, FK → `auth.users` | cascade delete |
| `display_name` | text, nullable | 1–50 chars; the only client-writable column |
| `institution_id` | uuid FK, nullable | set by trigger from a confirmed email's domain |
| `institution_email_verified_at` | timestamptz, nullable | set with `institution_id` (check constraint keeps both null or both set) |
| `created_at`, `updated_at` | timestamptz | `updated_at` maintained by trigger |

RLS: users can `select` and `update` only their own row (`auth.uid() = id`).
Column grants allow `update (display_name)` only; inserts come from the trigger.

### Functions and triggers
- `institution_for_email(email) → uuid` — `security definer`; exact domain wins,
  then the longest `include_subdomains` match. Not callable by clients.
- `sync_profile_from_auth_user()` — trigger `on_auth_user_synced` on
  `auth.users` (insert, or update of `email`, `email_confirmed_at`,
  `last_sign_in_at`). Creates the profile and sets/clears the institution.
  Only confirmed emails are matched.

### Student verification semantics
`institution_email_verified_at` means "this account has confirmed access to an
inbox at a configured institution domain". It is **not** proof of enrolment,
and personal emails never set it.

### Adding a university
```sql
with i as (insert into public.institutions (name) values ('Example University') returning id)
insert into public.institution_domains (domain, institution_id, include_subdomains)
select 'students.example.ac.ke', id, false from i;
```
Existing users are matched at their next sign-in.

## Posts (Milestone 04 — `20261128200000_posts_and_media.sql`, applied 2026-11-28 via SQL editor)

### `public.posts`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | future votes/comments reference this |
| `author_id` | uuid FK → `auth.users` | always the real author; cascade delete; never returned to other users |
| `body` | text, nullable | trimmed, 1–2000 chars; a post needs body or media (enforced by `create_post`) |
| `is_anonymous` | boolean | fixed at creation |
| `institution_id` | uuid FK → `institutions`, nullable | author's matched institution when posting; set null if the institution is deleted |
| `created_at` | timestamptz | |

Indexes: `(created_at desc, id desc)` for the feed, `author_id`, partial
`(institution_id, created_at desc)` for future university feeds.
RLS: authors can `select` their own rows. No insert/update/delete grants.

### `public.post_media`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | |
| `post_id` | uuid FK → `posts` | cascade delete |
| `storage_path` | text, unique | object name in `post-media` |
| `media_type` | text | `image` or `video`, derived from the stored object's MIME type |
| `mime_type`, `size_bytes` | text, bigint | copied from storage metadata |
| `position` | smallint 0–3 | unique per post (max 4 files) |
| `created_at` | timestamptz | |

RLS: signed-in users can `select` (no author data). No client writes.

### Storage bucket `post-media`
Private; 50 MB file limit (images limited to 10 MB by `create_post`); allowed
MIME types JPEG, PNG, WebP, GIF, MP4, QuickTime, WebM. Policies on
`storage.objects`: insert for signed-in users (one folder level); select for
attached media or the uploader's own files; delete for the uploader when the
file is not attached. Paths are `<random 128-bit hex>/<n>.<ext>`, never a user id.
Storage still records the uploader (`owner_id`) for moderation.

### Functions
- `create_post(p_body, p_is_anonymous, p_media)` — `security definer`. Sets
  `author_id = auth.uid()`, snapshots the profile's `institution_id`, verifies
  each media object exists in `post-media`, belongs to the caller and is not
  reused, takes MIME type and size from storage metadata, inserts post + media
  in one transaction.
- `get_feed(p_before_created_at, p_before_id, p_limit)` — `security definer`,
  signed-in only. Returns posts newest first without `author_id`; returns
  `display_name` only for non-anonymous posts; `is_mine` tells the caller which
  posts are theirs.

### Anonymity guarantees and limits
- Other users never receive `author_id` for any post, or a name for anonymous posts.
- Admins (dashboard/service role) can always see the author, for moderation.
- Not covered yet: rate limiting, deletion, reporting.

## Engagement (Milestone 05 — `20261128210000_post_engagement.sql`, applied)

### `public.post_votes`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | |
| `post_id` | uuid FK → `posts` | cascade delete |
| `user_id` | uuid FK → `auth.users` | the voter; cascade delete; never returned to other users |
| `value` | smallint | `1` or `-1` (check constraint) |
| `created_at`, `updated_at` | timestamptz | `updated_at` maintained by trigger |

Unique `(post_id, user_id)`: one vote per user per post (removing a vote deletes
the row). Index on `user_id`. RLS: voters can `select` their own rows; no client
insert/update/delete grants.

### `public.post_comments`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | |
| `post_id` | uuid FK → `posts` | cascade delete |
| `author_id` | uuid FK → `auth.users` | cascade delete; never returned to other users |
| `parent_comment_id` | uuid, nullable | set for replies; composite FK `(parent_comment_id, post_id)` → `(id, post_id)` so a reply always belongs to its parent's post |
| `body` | text, nullable | trimmed, 1–1000 chars while live; null once deleted (check constraint) |
| `created_at`, `updated_at` | timestamptz | |
| `deleted_at` | timestamptz, nullable | soft delete by the author |

Trigger `post_comments_enforce_depth` rejects a reply whose parent is itself a
reply, and turning a comment that has replies into a reply, so there is exactly
one reply level. Indexes: partial `(post_id, created_at, id)` for top-level
comments, partial `(parent_comment_id, created_at, id)` for replies, partial
`(post_id) where deleted_at is null` for counts, `author_id`.
RLS: authors can `select` their own rows; no client insert/update/delete grants.

### Functions
- `set_post_vote`, `get_post_comments`, `add_post_comment`,
  `delete_post_comment` — see `API_DOCUMENTATION.md`.
- `get_feed` is replaced (same parameters and privacy rules) to add
  `upvotes`, `downvotes`, `score`, `my_vote` and `comment_count`, computed per
  page row from indexed aggregates. There are no stored counters.

### Anonymity
- Votes and comments never return `author_id`/`user_id`, so votes on an
  anonymous post reveal nothing about who wrote it.
- Comments are always shown under the commenter's profile name. There is no
  "post author" badge, so the author of an anonymous post who comments is shown
  only as an ordinary commenter.

## Activities (Milestone 06 — `20261128220000_activities.sql`, applied)

### `public.activities`
| Column | Type | Notes |
| --- | --- | --- |
| `id` | uuid PK | |
| `host_id` | uuid FK `auth.users` | set to `auth.uid()` by `create_activity()`; never returned by read functions |
| `title` | text | 3–80 chars, trimmed |
| `description` | text null | ≤ 1000 chars, trimmed |
| `category` | text | `social`, `study`, `sports`, `food`, `music`, `other` (default) |
| `place_name` | text null | ≤ 120 chars, trimmed |
| `latitude` / `longitude` | double precision | −90…90 / −180…180 |
| `starts_at` / `ends_at` | timestamptz | `ends_at > starts_at`, at most 7 days; no end given → start + 3 h |
| `status` | text | `active` or `cancelled` (with `cancelled_at`) |
| `created_at` / `updated_at` | timestamptz | `updated_at` via `set_updated_at` |

Indexes: `(latitude, longitude) where status = 'active'`, `(ends_at) where status = 'active'`, `(host_id)`.

RLS: hosts may select their own rows; no direct insert/update/delete for any
client role; nothing for `anon`.

### Functions
- `create_activity(title, description, category, place_name, latitude, longitude, starts_at, ends_at)` → uuid. Start must be within the last hour and the next 365 days; end must be in the future.
- `update_activity(activity_id, …same…)` — host only, not cancelled or ended; a changed start must not be in the past.
- `cancel_activity(activity_id)` — host only, not ended; repeat calls are no-ops.
- `get_activities_in_bounds(min_lat, min_lng, max_lat, max_lng, center_lat, center_lng, limit)` — active, not ended; nearest to the centre first (haversine), else soonest; `min_lng > max_lng` crosses the antimeridian; limit 1–200 (default 100).
- `get_activity(activity_id)` — any activity, including ended/cancelled.
- Both reads return `phase` (`upcoming`/`live`/`ended`/`cancelled` from `now()`), `host_display_name`, `is_mine`, `distance_m`; never `host_id` or email.
- Trigger `activities_broadcast` → `realtime.send({id, op}, 'activity_changed', 'activities', private => true)`.
- Policy on `realtime.messages`: signed-in users may receive broadcasts on topic `activities` only.

No user locations are stored anywhere.

## Pods (Milestone 07 — `20261129000000_pods.sql`, not applied)

### `public.pods`
`id`, `name` (3–60, trimmed), `description` (≤ 500, trimmed, nullable),
`visibility` (`public`/`private`), `created_at`, `updated_at`. No creator column;
ownership lives in `pod_members`.

### `public.pod_members`
`id` (member handle exposed to clients), `pod_id`, `user_id`, `role`
(`owner`/`admin`/`member`), `joined_at`, `removed_at`. Unique `(pod_id, user_id)`;
one owner per pod (partial unique index); the owner cannot be removed.
Trigger `pod_members_enforce_limit` locks the pod row and rejects a 501st current
member (`pod_full`). Leaving deletes the row; removal sets `removed_at`.

### `public.pod_invites`
`id`, `pod_id`, `invitee_id`, `invited_by`, `status`
(`pending`/`accepted`/`declined`/`revoked`), `created_at`, `responded_at`.
At most one pending invite per person per pod.

### `public.pod_messages`
`id`, `pod_id`, `author_id`, `body` (1–2000, null once deleted), `created_at`,
`deleted_at`, `deleted_by`.

### Access
- RLS on all four tables; no client inserts/updates/deletes. Direct selects see
  only the caller's own memberships, invites (without `invited_by`), messages in
  pods they still belong to, and pods they belong to.
- Helpers: `pod_role()`, `pod_member_count()`, `pod_user_for_email()` (not
  executable by clients), `is_pod_member()`, `can_receive_pod_topic()`.
- Lock order (D-057): `join_pod`, `leave_pod`, `remove_pod_member`,
  `set_pod_member_role`, `invite_to_pod`, `revoke_pod_invite` and
  `respond_to_pod_invite` lock the pod row (`for no key update`) first, then
  membership rows, then invite rows. SQL tests check this order and run
  overlapping operations in parallel sessions.
- Realtime: triggers `pod_messages_broadcast` and `pod_members_broadcast`; policy
  "Pod members can receive pod updates" on `realtime.messages`.

## Planned entities (not designed yet)
Badges, notifications. Columns and relationships will be designed once the
open questions in `PRODUCT_REQUIREMENTS.md` are answered.
