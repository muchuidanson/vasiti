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

## Pod RPCs (Milestone 07 — `20261129000000_pods.sql`, not applied)
All are `security definer`, `authenticated` only, and act as `auth.uid()`.
Errors are raised with stable messages mapped by `mapPodException()`.

| Function | Returns | Notes |
| --- | --- | --- |
| `create_pod(p_name, p_description, p_visibility)` | `uuid` | Caller becomes owner |
| `update_pod(p_pod_id, p_name, p_description)` | void | Owner/admin |
| `get_pod(p_pod_id)` | pod row | Public, member, or pending invitee; else no row |
| `get_my_pods()` | pod rows | Current memberships |
| `discover_pods(p_query, p_before_created_at, p_before_id, p_limit)` | pod rows | Public only, name search, keyset paging, max 50 |
| `join_pod(p_pod_id)` | void | Public only; `removed_from_pod`, `pod_full` |
| `leave_pod(p_pod_id)` | void | `owner_cannot_leave` |
| `get_pod_members(p_pod_id)` | `member_id, display_name, role, joined_at, is_me` | Members only |
| `remove_pod_member(p_member_id)` | void | Owner: admins/members; admin: members |
| `set_pod_member_role(p_member_id, p_role)` | void | Owner only; `admin`/`member` |
| `invite_to_pod(p_pod_id, p_email)` | void | Owner/admin; same result for any valid email |
| `revoke_pod_invite(p_pod_id, p_email)` | void | Owner/admin; same result for any valid email |
| `get_my_pod_invites()` | `invite_id, pod_id, pod_name, pod_description, visibility, member_count, invited_by_display_name, created_at` | Caller's pending invites |
| `respond_to_pod_invite(p_invite_id, p_accept)` | void | `pod_full` keeps the invite pending |
| `get_pod_messages(p_pod_id, p_before_created_at, p_before_id, p_limit, p_message_id)` | `id, body, author_display_name, is_mine, is_deleted, created_at` | Members only, newest first, max 100 |
| `send_pod_message(p_pod_id, p_body)` | message row | 1–2000 chars after trim |
| `delete_pod_message(p_message_id)` | void | Author, admin or owner; soft delete |

Pod rows: `id, name, description, visibility, member_count, my_role` plus
`has_pending_invite, is_removed` (`get_pod`) or `last_message_at` (`get_my_pods`).

Realtime: private topic `pod:<pod_id>`, events `message_changed` (`{id, op}`)
and `members_changed` (`{op}`); only current members may receive them.

## Storage
| Bucket | Public | Limits | Access |
| --- | --- | --- | --- |
| `post-media` | no | 50 MB per file; JPEG, PNG, WebP, GIF, MP4, MOV, WebM | Upload: signed-in, one folder level. Read: signed-in, attached media or own uploads (via 1-hour signed URLs). Delete: uploader, unattached files only |

See `DATABASE_SCHEMA.md` for columns and policies.
