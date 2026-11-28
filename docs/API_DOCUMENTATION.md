# API Documentation

Vasiti uses Supabase directly; there is no custom backend API.

## Planned approach
- The client talks to Supabase directly via `supabase_flutter`
  (PostgREST for tables, Auth, Storage, Realtime), protected by RLS.
- Logic that needs elevated privileges or must not run on the client
  goes into Supabase Edge Functions in `supabase/functions/`.
- All Supabase access in Flutter lives in `features/<feature>/data/`
  repositories; UI never calls Supabase directly.

## Client configuration
| Variable | Where | Notes |
| --- | --- | --- |
| `SUPABASE_URL` | `.env` → `--dart-define-from-file` | Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | `.env` → `--dart-define-from-file` | Publishable/anon key; public |
| Service-role key | Edge Function secrets only | **Never** in the app or repo |

## Auth (Supabase Auth, Milestone 03)
| Call | Used in | Purpose |
| --- | --- | --- |
| `auth.signInWithOtp(email, shouldCreateUser: true)` | `SupabaseAuthRepository.requestEmailOtp` | Emails a one-time code; creates the user if new |
| `auth.verifyOTP(type: OtpType.email, email, token)` | `verifyEmailOtp` | Exchanges the code for a persisted session |
| `auth.signOut()` | `signOut` | Ends the session |
| `auth.currentUser`, `auth.onAuthStateChange` | `authStateChanges` | Restored session and changes |

Error mapping (`mapAuthException`):

| Supabase | `AuthFailureType` |
| --- | --- |
| `AuthRetryableFetchException` | `network` |
| `otp_expired`; `validation_failed` on verify | `invalidOrExpiredOtp` |
| `over_email_send_rate_limit`, `over_request_rate_limit`, HTTP 429 | `rateLimited` |
| `email_address_invalid`; `validation_failed` on request | `invalidEmail` |
| `signup_disabled`, `email_provider_disabled`, `otp_disabled` | `signInDisabled` |
| `email_address_not_authorized` | `emailDeliveryUnavailable` |
| anything else | `unknown` |

Dashboard requirements: Email provider enabled; "Magic Link" and "Confirm
signup" templates must include `{{ .Token }}` so the email contains a code;
custom SMTP for real users.

## Tables
| Table | Access from the app | RLS |
| --- | --- | --- |
| `profiles` | `select id, display_name, institution_email_verified_at, institution:institutions(name)` where `id = user` (`SupabaseProfileRepository`) | own row only |
| `institutions`, `institution_domains` | read-only (not used by the app yet) | signed-in read |

| `posts` | not read directly; own rows only via RLS | author only |
| `post_media` | not read directly (used by storage policy) | signed-in read |
| `post_votes` | not read directly; own rows only via RLS | voter only |
| `post_comments` | not read directly; own rows only via RLS | author only |

## Posts RPCs (Milestone 04; `get_feed` extended in Milestone 05)
| RPC | Params | Returns | Notes |
| --- | --- | --- | --- |
| `get_feed` | `p_before_created_at timestamptz?`, `p_before_id uuid?`, `p_limit int` (1–50, default 20) | rows `id, body, is_anonymous, created_at, author_display_name, is_mine, media jsonb[{path,type,mime}], upvotes, downvotes, score, my_vote, comment_count` (engagement columns from M05) | Newest first; keyset cursor = last row. No `author_id`; name is null for anonymous posts. Signed-in only |
| `create_post` | `p_body text?`, `p_is_anonymous bool`, `p_media jsonb [{path}]` | new post `uuid` | Author = `auth.uid()`. Each path must be an object in `post-media` uploaded by the caller and not used before |

`create_post` error messages (mapped by `mapPostgrestException`): `post_empty`,
`post_too_long`, `too_many_media`, `media_too_large`, `invalid_media`,
`media_not_found`, `media_already_used`, `not_authenticated`.

## Engagement RPCs (Milestone 05 — `20261128210000_post_engagement.sql`)
All are `security definer`, signed-in only (no `anon` grant) and act as `auth.uid()`.
None returns `author_id`, `user_id` or emails. Used by `SupabaseEngagementRepository`.

| RPC | Params | Returns | Notes |
| --- | --- | --- | --- |
| `set_post_vote` | `p_post_id uuid`, `p_value int` (`1`, `-1`, `0` = remove) | one row `upvotes, downvotes, score, my_vote` | Idempotent upsert of the caller's single vote; the client sends the target state (tapping the active vote sends `0`) |
| `get_post_comments` | `p_post_id uuid`, `p_after_created_at timestamptz?`, `p_after_id uuid?`, `p_limit int` (1–50, default 20) | rows `id, post_id, parent_comment_id, body, created_at, author_display_name, is_mine, is_deleted` | Oldest first. Pages top-level comments by `(created_at, id)`; each page's replies follow its top-level rows. Deleted comments appear (as `is_deleted`, no body/name) only while they have visible replies |
| `add_post_comment` | `p_post_id uuid`, `p_body text`, `p_parent_comment_id uuid?` | the new row (same shape) | Trims the body; a parent must be a live top-level comment on the same post |
| `delete_post_comment` | `p_comment_id uuid` | void | Author only; soft delete (body cleared) so other users' replies survive |

Error messages (mapped by `mapPostgrestException`): `invalid_vote`,
`post_not_found`, `comment_empty`, `comment_too_long`, `comment_not_found`,
`invalid_parent`, `reply_to_reply`, `not_comment_author`, `not_authenticated`.

## Activity RPCs (Milestone 06 — `20261128220000_activities.sql`)
| Function | Returns | Notes |
| --- | --- | --- |
| `create_activity(p_title, p_description, p_category, p_place_name, p_latitude, p_longitude, p_starts_at, p_ends_at)` | uuid | Host is `auth.uid()` |
| `update_activity(p_activity_id, …same…)` | void | Host only |
| `cancel_activity(p_activity_id)` | void | Host only |
| `get_activities_in_bounds(p_min_lat, p_min_lng, p_max_lat, p_max_lng, p_center_lat, p_center_lng, p_limit)` | rows | Upcoming and live only |
| `get_activity(p_activity_id)` | row | Any phase |

Rows: `id`, `title`, `description`, `category`, `place_name`, `latitude`,
`longitude`, `starts_at`, `ends_at`, `phase`, `host_display_name`, `is_mine`,
`distance_m`. Only `authenticated` may execute.

Errors (mapped by `mapActivityException`): `invalid_title`,
`description_too_long`, `place_name_too_long`, `invalid_category`,
`invalid_coordinates`, `invalid_start_time`, `invalid_end_time`,
`activity_not_found`, `not_activity_host`, `activity_cancelled`,
`activity_ended`, `not_authenticated`.

Realtime: private broadcast channel `activities`, event `activity_changed`,
payload `{id, op}`. Clients reload through `get_activities_in_bounds()`.

## Storage
| Bucket | Public | Limits | Access |
| --- | --- | --- | --- |
| `post-media` | no | 50 MB per file; JPEG, PNG, WebP, GIF, MP4, MOV, WebM | Upload: signed-in, one folder level. Read: signed-in, attached media or own uploads (via 1-hour signed URLs). Delete: uploader, unattached files only |

See `DATABASE_SCHEMA.md` for columns and policies.
