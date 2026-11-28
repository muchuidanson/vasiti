# API Documentation

**No backend API exists yet** (Milestone 01).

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

## Endpoints
None yet. Document each table, RPC and Edge Function here as it is added:
name, purpose, inputs, outputs, auth requirement, RLS policy reference.
