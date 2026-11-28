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

## Posts RPCs (Milestone 04, migration not yet applied)
| RPC | Params | Returns | Notes |
| --- | --- | --- | --- |
| `get_feed` | `p_before_created_at timestamptz?`, `p_before_id uuid?`, `p_limit int` (1–50, default 20) | rows `id, body, is_anonymous, created_at, author_display_name, is_mine, media jsonb[{path,type,mime}]` | Newest first; keyset cursor = last row. No `author_id`; name is null for anonymous posts. Signed-in only |
| `create_post` | `p_body text?`, `p_is_anonymous bool`, `p_media jsonb [{path}]` | new post `uuid` | Author = `auth.uid()`. Each path must be an object in `post-media` uploaded by the caller and not used before |

`create_post` error messages (mapped by `mapPostgrestException`): `post_empty`,
`post_too_long`, `too_many_media`, `media_too_large`, `invalid_media`,
`media_not_found`, `media_already_used`, `not_authenticated`.

## Storage
| Bucket | Public | Limits | Access |
| --- | --- | --- | --- |
| `post-media` | no | 50 MB per file; JPEG, PNG, WebP, GIF, MP4, MOV, WebM | Upload: signed-in, one folder level. Read: signed-in, attached media or own uploads (via 1-hour signed URLs). Delete: uploader, unattached files only |

See `DATABASE_SCHEMA.md` for columns and policies.
