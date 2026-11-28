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

## Planned entities (not designed yet)
Comments, pods, pod memberships, messages, status pins,
badges, notifications. Columns and relationships will be designed once the
open questions in `PRODUCT_REQUIREMENTS.md` are answered.
