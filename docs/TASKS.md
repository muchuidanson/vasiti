# Tasks

Legend: [x] done · [ ] not started · [~] in progress · [!] blocked

## Milestone 01 — Project Foundation
- [x] Connect workspace to GitHub repo `muchuidanson/vasiti (originally Mdanson-code/vasiti)`, branch `main`
- [x] Repository visibility set to **private** (changed by owner)
- [x] Inspect toolchain (Flutter 3.50.1 / Dart 3.14.0)
- [x] Create Flutter app in repo root (`vasiti`, display name "Vasiti", Android/iOS/web)
- [x] Add `flutter_riverpod`, `go_router`, `supabase_flutter` (resolver-chosen versions)
- [x] Create feature-first folder structure and `supabase/`, `assets/`, `docs/`
- [x] Write documentation set (`README.md`, `AGENTS.md`, `docs/*`)
- [x] Entry point, Riverpod, GoRouter, theme, placeholder welcome screen
- [x] App runs without Supabase credentials
- [x] `.env.example`, `.gitignore` hardening, RLS requirements documented
- [x] `flutter pub get`, `dart format .`, `flutter analyze`, `flutter test` pass
- [x] `flutter build web` succeeds
- [ ] Android build/run — not verified (no Android SDK on the build machine)
- [ ] iOS build/run — not verified (requires macOS/Xcode)
- [x] Commit and push

## Milestone 02 — Application Navigation Shell
- [x] `StatefulShellRoute.indexedStack` with four persistent branches
- [x] Named route per destination (`home`, `aroundYou`, `pods`, `me`); `/` → `/home`
- [x] Placeholder screens: Home, Around You, Pods, Me
- [x] Reusable adaptive navigation (bottom bar < 600 dp, rail ≥ 600 dp), theme colours only
- [x] Tab state preserved; re-tapping a tab resets it to its root
- [x] System back: non-Home tab → Home; Home → exit
- [x] Tests: initial route, all tabs, named routes, selected tab, state preservation, back, wide layout
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 03 — Authentication Foundation
- [x] Supabase project connected through existing `.env` / `--dart-define-from-file` config
- [x] Email OTP request (`signInWithOtp`) and verification (`verifyOTP`, type `email`)
- [x] Riverpod auth state (`authStateProvider`, `authStatusProvider`); session persisted by `supabase_flutter`
- [x] Sign-out (Me tab)
- [x] Auth-aware routing: splash while restoring, sign-in flow outside the shell, all tabs protected
- [x] Screens: splash, sign-in (email), verify code (resend cooldown, change email)
- [x] Errors: validation, invalid/expired code, rate limit, network, disabled provider, delivery, not configured
- [x] Migration: `profiles` (1:1 with `auth.users`), `institutions`, `institution_domains`, RLS, sync trigger
- [x] Configurable institutional-domain matching (no hardcoded university)
- [x] Migration tested on local PostgreSQL 15 with a stub `auth` schema
- [x] Tests: validators, error mapping, redirects, auth state, OTP controller, full sign-in/sign-out flow
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [x] Migrations applied to the Supabase project via the Management API (2026-11-28)
- [x] Removed a pre-existing broken `on_auth_user_created` trigger that would have failed every sign-up
- [x] "Magic Link" and "Confirm signup" email templates now send the `{{ .Token }}` code
- [ ] **Owner:** configure custom SMTP before inviting real users
- [ ] **Owner:** add institutions and their email domains (dashboard / SQL)
- [ ] End-to-end sign-in with a real inbox — not verified by the agent (owner to try)
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 04 — Home Feed Foundation: Posts v1
- [x] Migration `20261128200000_posts_and_media.sql`: `posts`, `post_media`, private `post-media` bucket, RLS, `create_post()`, `get_feed()`
- [x] Migration tested on local PostgreSQL 15 with stub `auth` and `storage` schemas (RLS, anonymity, spoofing, limits)
- [x] Home feed: newest first, keyset pagination (20 per page, loads on scroll), pull-to-refresh, loading / empty / error states
- [x] Responsive post cards (max width 640 dp), image grid, tap-to-play video
- [x] Create post (`/compose`): text, up to 4 photos/videos, anonymous toggle, validation, per-file upload progress, errors
- [x] Anonymous posts never show a name; `author_id` never leaves the database
- [x] New packages `image_picker`, `video_player` (D-029)
- [x] Tests: validation, data mapping, anonymous display, feed paging/refresh/errors, create-post flow
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [x] Owner applied `20261128200000_posts_and_media.sql` via the SQL editor (verified read-only, 2026-11-28)
- [ ] Live end-to-end posting/upload — not verified by the agent (owner to try)
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 05 — Post Engagement v1
- [x] Migration `20261128210000_post_engagement.sql`: `post_votes`, `post_comments`, RLS, one-level reply trigger, same-post composite FK, `set_post_vote()`, `get_post_comments()`, `add_post_comment()`, `delete_post_comment()`, `get_feed()` with engagement totals
- [x] Migration tested on local PostgreSQL with stub `auth`/`storage` schemas (`supabase/tests/post_engagement_test.sql`, `run_local.sh`)
- [x] Up/down votes on post cards: net score, current vote, tap again to remove, switch, optimistic update with rollback, repeat taps ignored
- [x] Comment count on post cards; comments screen (`/posts/:postId/comments`) oldest first, loading / empty / error states, load more
- [x] Comments and one level of replies with author names; authors delete their own (soft delete keeps replies)
- [x] Anonymous posts stay anonymous; feed still never returns `author_id`
- [x] Tests: vote rules, data mapping, voting controller, comments controller, feed and comments UI
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [ ] **Owner:** run `20261128210000_post_engagement.sql` in the SQL editor
- [ ] Live end-to-end voting/commenting — not verified by the agent (owner to try)
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 06 — Live Activity Map v1
- [x] Migration `20261128220000_activities.sql`: `activities` table (coordinates, start/end, status), RLS, map-bounds index, `create_activity()`, `update_activity()`, `cancel_activity()`, `get_activities_in_bounds()`, `get_activity()`, Realtime broadcast trigger and `realtime.messages` policy
- [x] Migration tested on local PostgreSQL with stub `auth`/`storage`/`realtime` schemas (`supabase/tests/activities_test.sql`)
- [x] Around You map (`flutter_map`, OpenStreetMap tiles by default): markers, pan/zoom, nearby strip, loading / empty / error states
- [x] Marker preview (title, time, place, host name) and activity details screen
- [x] Create and edit with the location picked on a map; hosts can cancel
- [x] Lifecycle: upcoming / live / ended / cancelled computed on the server; ended activities drop off the map
- [x] Live updates over a private Realtime broadcast channel, debounced reloads, reload on reconnect
- [x] Optional location: read once on request, never stored or uploaded
- [x] Tests: rules, lifecycle, geography, data mapping, map controller, ownership, screens
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [ ] **Owner:** run `20261128220000_activities.sql` in the SQL editor
- [ ] **Owner:** pick a production map tile provider and set `MAP_TILE_URL`
- [ ] Live end-to-end activities and Realtime — not verified by the agent (owner to try)
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 07 — Pods v1
- [x] Migration `20261129000000_pods.sql`: `pods`, `pod_members`, `pod_invites`,
      `pod_messages`, RLS, security-definer RPCs, Realtime policy (not applied to live)
- [x] Public/private pods, roles, join/leave, invites by email, moderation, 500 limit
- [x] Text chat with live updates on private topic `pod:<pod_id>`
- [x] `features/pods` domain/data/presentation, routes inside the Pods tab
- [x] SQL tests `pods_test.sql`; Flutter tests `pods_test.dart`
- [x] Docs updated; feature branch `feature/m07-pods` + PR
- [ ] Owner: review and run the migration in the SQL editor, then merge

## Backlog (needs product decisions — see PRODUCT_REQUIREMENTS.md open questions)
- [ ] Student enrolment verification beyond institutional email (method not decided)
- [ ] Profile editing (display name, avatar)
- [ ] Admin tooling for institutions/domains
- [ ] Post deletion, editing rules, reporting/moderation
- [ ] University-filtered feed (`posts.institution_id` is stored)
- [ ] Comment editing, comment reporting, rate limiting
- [ ] Around You: attendance/RSVP, activity search and filters, marker clustering
- [ ] Pods v2: ownership transfer, deletion, attachments, unread counts, notifications
- [ ] Profiles and badges
- [ ] Notifications
- [ ] Brand design system, app icon, splash
- [ ] CI (GitHub Actions running format/analyze/test)
