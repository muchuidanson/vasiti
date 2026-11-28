# Handover

_Last updated: 2026-11-29 — Milestone 07 (Pods) on branch `feature/m07-pods`, PR open, not merged._

Repository: https://github.com/muchuidanson/vasiti (private, default branch `main`).
Transferred from `fatmikeorg/vasiti` with full history; update old clones with
`git remote set-url origin https://github.com/muchuidanson/vasiti.git`.

## Current state
- Runnable Flutter app with a four-tab navigation shell: **Home**, **Around
  You**, **Pods**, **Me** (GoRouter `StatefulShellRoute.indexedStack`). All four
  tabs have real screens. See "Navigation" in `ARCHITECTURE.md`.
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
- **Post engagement** (Milestone 05): votes, comments and one reply level via
  `set_post_vote()`, `get_post_comments()`, `add_post_comment()`,
  `delete_post_comment()`; totals come with `get_feed()`. The migration
  `20261128210000_post_engagement.sql` is **applied** (confirmed by the owner).
- **Around You activity map** (Milestone 06): `flutter_map` with markers for
  upcoming and live activities, create/edit/cancel, live updates over the
  private Realtime topic `activities`. The migration
  `20261128220000_activities.sql` is **applied** (confirmed by the owner). Map tiles come from `MAP_TILE_URL` (default:
  OpenStreetMap's free servers, light use only — switch before launch).
  Location is optional and read once on request.
- SQL tests: `supabase/tests/run_local.sh` applies all migrations to a throwaway
  local PostgreSQL database with stub Supabase schemas and runs the tests.
- Workflow: the owner runs new migrations in the SQL editor; agents commit the
  migration and send its full SQL for review.
- **Pods** (Milestone 07): public and private pods, owner/admin/member roles,
  join/leave, email invites to registered accounts, text chat with live
  updates on the private Realtime topic `pod:<pod_id>`, moderation, 500-member
  limit. Routes `/pods/new`, `/pods/:podId`, `/pods/:podId/info`,
  `/pods/:podId/edit`. The migration `20261129000000_pods.sql` is **not
  applied** — the owner reviews and runs it in the SQL editor after the PR is
  approved. Until then the Pods tab shows an error state.

## Toolchain used
Flutter 3.50.1 (stable), Dart 3.14.0, on Linux.

## Verification
| Check | Result |
| --- | --- |
| `flutter pub get` | OK |
| `dart format .` | OK |
| `flutter analyze` | No issues |
| `flutter test` | 144/144 passed |
| All 6 migrations + `activities_test.sql`, `pods_test.sql`, `post_engagement_test.sql` on local PostgreSQL 14 (stub `auth`/`storage`/`realtime`, `dblink` for the concurrent-join test) | OK |
| Pods migration on live project | **Not applied** (owner to run after review) |
| Engagement and activities migrations on live project | Applied (owner) |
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
8. No post deletion, comment editing, reporting or rate limiting yet.
9. Supabase returns the same error for wrong and expired codes, so the app
   shows one combined "invalid or expired" message.
I. Activities have no attendance/RSVP, search, filters or marker clustering;
    the map loads at most 100 activities per view.
12. Realtime broadcast needs `realtime.send` (present on current Supabase
    projects). Live activity and pod updates are unverified against the live project.
13. Pods v1 has no ownership transfer, pod deletion, invite links, attachments,
    message editing, reactions, read receipts, typing indicators, unread counts,
    push notifications, reporting or rate limiting (out of scope).
14. A removed member's open Realtime channel may keep receiving `{id, op}`
    hints until Realtime re-checks the policy, but every reload goes through
    `get_pod_messages()`, which rejects non-members, so no content leaks.
15. `main` has no branch protection and there are no CI workflows.

## How to continue
1. Read `AGENTS.md`, `docs/DEVELOPMENT_SOP.md`, `docs/ARCHITECTURE.md`.
2. `flutter pub get && flutter test` to confirm a green baseline.
3. M07: after owner review, deploy the migration (below), then merge PR #1.
   The next milestone needs approval.

## Deploying the M07 migration (owner)
1. Read-only pre-check in the SQL editor (all four must be non-null, and
   `pods` must be null):
   `select to_regclass('public.profiles'), to_regclass('public.post_votes'),
   to_regclass('public.activities'), to_regprocedure('realtime.send(jsonb,text,text,boolean)'),
   to_regclass('public.pods');`
2. Paste the whole of `supabase/migrations/20261129000000_pods.sql` into a new
   SQL editor query and run it once. Do not use `supabase db push`.
3. Read-only post-check: `select count(*) from pg_proc where proname in
   ('create_pod','join_pod','respond_to_pod_invite','get_pod_messages');`
   → 4, and `select relrowsecurity from pg_class where relname in
   ('pods','pod_members','pod_invites','pod_messages');` → 4 × true.
4. Smoke test in the app with two accounts: create a private pod, invite the
   other account by email, accept, chat both ways, remove the member.
5. Rollback (only if needed, destroys all pod data): drop the four tables
   with `cascade`, then the `public.pod_*`/`*_pod*` functions and the policy
   "Pod members can receive pod updates" on `realtime.messages`.
