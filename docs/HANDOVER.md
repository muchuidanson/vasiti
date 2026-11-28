# Handover

_Last updated: 2026-11-28 — end of Milestone 04._

Repository: https://github.com/Mdanson-code/vasiti (private, branch `main`).

## Current state
- Runnable Flutter app with a four-tab navigation shell: **Home**, **Around
  You**, **Pods**, **Me** (GoRouter `StatefulShellRoute.indexedStack`). Each tab
  is a placeholder screen. See "Navigation" in `ARCHITECTURE.md`.
- Bottom `NavigationBar` on phones, `NavigationRail` at ≥ 600 dp width.
- Riverpod, GoRouter and a Material 3 theme are wired up.
- **Email OTP authentication** (Milestone 03): splash → sign-in → verify code →
  tabs; all tabs require a session; sign-out on the Me tab. See
  "Authentication" in `ARCHITECTURE.md`.
- Supabase project: `https://ziobbznlpmyuiqwpltek.supabase.co`. Credentials
  live only in a local, git-ignored `.env` (`SUPABASE_URL`,
  `SUPABASE_PUBLISHABLE_KEY`), passed via `--dart-define-from-file=.env`.
  Without them the app runs and shows "Backend not configured" on sign-in.
- The two Milestone 03 migrations are **applied** to the Supabase
  project (via the Management API SQL endpoint; not tracked in
  `supabase_migrations`, so `supabase db push` would try to re-run them —
  mark them applied with `supabase migration repair` before using the CLI).
- Email templates "Magic Link" and "Confirm signup" send the 6-digit code
  (`{{ .Token }}`); OTP expiry is 1 hour.
- **Home feed and posting** (Milestone 04): feed via `get_feed()`, posting via
  `create_post()`, media in the private `post-media` bucket. The migration
  `20261128200000_posts_and_media.sql` is **applied** (by the owner in the SQL
  editor; tables, RLS, functions, bucket and policies verified read-only on
  2026-11-28). Like M03, it is not tracked in `supabase_migrations`.
- Workflow: the owner runs new migrations in the SQL editor; agents commit the
  migration and send its full SQL for review.
- Around You and Pods are placeholders.

## Toolchain used
Flutter 3.50.1 (stable), Dart 3.14.0, on Linux.

## Verification
| Check | Result |
| --- | --- |
| `flutter pub get` | OK |
| `dart format .` | OK |
| `flutter analyze` | No issues |
| `flutter test` | 49/49 passed |
| Posts migration on local PostgreSQL 15 (stub `auth`/`storage`) | OK |
| Migration on local PostgreSQL 15 (stub `auth` schema) | OK, RLS checked |
| Live database: tables, RLS, trigger (rolled-back probe sign-ups) | OK |
| Live sign-in with a real inbox | **Not tested** by the agent |
| Posts migration on live project | Applied; objects verified read-only |
| Live posting / uploads | **Not tested** by the agent (owner to try) |
| `flutter build web` | OK |
| Android build | **Not tested** — no Android SDK on the build machine |
| iOS build | **Not tested** — requires macOS/Xcode |

## Known issues / blockers
1. Android and iOS builds are unverified.
2. Bundle id `com.vasiti.vasiti` is provisional (D-014).
3. Brand design (colors, logo, icon) not provided.
4. Product open questions listed in `PRODUCT_REQUIREMENTS.md`.
5. Owner setup still needed: configure custom SMTP (the built-in sender only
   delivers to project team members, about 2 emails/hour), add institutions.
6. The project has `postgis` and `pg_trgm` installed in `public` (pre-existing);
   `public.spatial_ref_sys` has RLS off. Not touched by Vasiti migrations.
7. Upload progress is per file, not per byte (`supabase_flutter` has no upload
   progress callback). Files are read fully into memory before upload.
8. No post deletion, reporting or rate limiting yet.
9. Supabase returns the same error for wrong and expired codes, so the app
   shows one combined "invalid or expired" message.

## How to continue
1. Read `AGENTS.md`, `docs/DEVELOPMENT_SOP.md`, `docs/ARCHITECTURE.md`.
2. `flutter pub get && flutter test` to confirm a green baseline.
3. Start the next approved milestone in `docs/TASKS.md` (none approved yet).
