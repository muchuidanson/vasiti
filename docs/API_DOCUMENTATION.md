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

See `DATABASE_SCHEMA.md` for columns and policies.
