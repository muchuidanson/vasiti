# Decision Log

| # | Date | Decision | Rationale | Status |
| --- | --- | --- | --- | --- |
| D-001 | 2026-11-28 | **Flutter + Dart** for the client | Single codebase for Android, iOS and web; locked by product owner | Accepted (locked) |
| D-002 | 2026-11-28 | **Supabase (PostgreSQL)** backend | Managed Postgres with Auth, Storage, Realtime, Edge Functions and RLS; locked | Accepted (locked) |
| D-003 | 2026-11-28 | **supabase_flutter** client SDK | Official Flutter SDK for Supabase; locked | Accepted (locked) |
| D-004 | 2026-11-28 | **Riverpod** (`flutter_riverpod`) for state/DI | Compile-safe providers, easy overrides in tests; locked | Accepted (locked) |
| D-005 | 2026-11-28 | **GoRouter** for navigation | Declarative, URL-based routing, redirects for auth; locked | Accepted (locked) |
| D-006 | 2026-11-28 | **Git + GitHub**, `main` default branch, private repo `vasiti` | Locked | Accepted (locked) |
| D-007 | 2026-11-28 | Flutter 3.50.1 stable / Dart 3.14.0 | Latest stable at project start | Accepted |
| D-008 | 2026-11-28 | Versions resolved by `flutter pub add`: `flutter_riverpod ^3.5.0`, `go_router ^18.1.4`, `supabase_flutter ^2.18.3` | Resolver-chosen latest compatible versions; `pubspec.lock` committed | Accepted |
| D-009 | 2026-11-28 | Keep template `material_ui` and `cupertino_icons` | Flutter 3.50 `flutter create` imports Material from `material_ui`; icons are template defaults | Accepted |
| D-010 | 2026-11-28 | Config via `--dart-define-from-file=.env`, no dotenv package | No extra dependency; secrets not bundled as assets; `.env` git-ignored | Accepted |
| D-011 | 2026-11-28 | Use Supabase **publishable key** (`publishableKey`), env var `SUPABASE_PUBLISHABLE_KEY` | `anonKey` is deprecated in supabase_flutter 2.18; legacy anon keys still work in the same variable | Accepted |
| D-012 | 2026-11-28 | Supabase init is optional at startup | App and tests must run without credentials | Accepted |
| D-013 | 2026-11-28 | Feature-first folders with data/domain/presentation | Maps to product areas; separates backend from UI; see ARCHITECTURE.md | Accepted |
| D-014 | 2026-11-28 | Android package / iOS bundle id `com.vasiti.vasiti` | `flutter create --org com.vasiti`; change before store release if a different org domain is owned | Accepted (revisit before release) |
| D-015 | 2026-11-28 | Platforms scaffolded: Android, iOS, web | Mobile-first product; web aids development/testing. Desktop omitted | Accepted |
| D-016 | 2026-11-28 | Navigation shell uses GoRouter `StatefulShellRoute.indexedStack` with 4 branches (Home, Around You, Pods, Me) | Keeps each tab's state alive; no extra navigation package needed | Accepted |
| D-017 | 2026-11-28 | Every primary route has a name in `AppRoutes`; `/` redirects to `/home` | Navigation by name survives path changes | Accepted |
| D-018 | 2026-11-28 | System back: non-Home tab → Home; Home → exit | Common Android pattern for bottom-nav apps; avoids accidental exits | Accepted |
| D-019 | 2026-11-28 | Adaptive navigation: `NavigationBar` < 600 dp, `NavigationRail` ≥ 600 dp | Material 3 window-size guidance; uses Flutter's built-in widgets only | Accepted |
| D-020 | 2026-11-28 | Milestone 01 `WelcomeScreen` removed; Home is the start destination | Superseded by the tab shell | Accepted |
| D-021 | 2026-11-28 | "Me" tab lives in `features/profile` | The Milestone 01 folder plan names the feature `profile`; "Me" is its tab label | Accepted |
| D-022 | 2026-11-28 | Email OTP is the only sign-in method; `shouldCreateUser: true` (sign-in and sign-up are one flow) | Product owner decision; no password storage | Accepted |
| D-023 | 2026-11-28 | Any valid email may register; institutional domains are optional and configurable in `institution_domains` | Multi-university launch; not hardcoded to one university | Accepted |
| D-024 | 2026-11-28 | A domain match is stored as `institution_email_verified_at`, never as "verified student" | An OTP proves inbox access, not enrolment | Accepted |
| D-025 | 2026-11-28 | Profiles and institution matching are maintained by a `security definer` trigger on `auth.users`; clients can only update `display_name` | Clients cannot self-assign an institution | Accepted |
| D-026 | 2026-11-28 | `AuthRepository` interface with Supabase and "unconfigured" implementations | App still runs without credentials; tests use a fake | Accepted |
| D-027 | 2026-11-28 | Router redirects read a `ValueNotifier<AuthStatus>` bridged from Riverpod (`refreshListenable`) | Router is created once, so tab state survives auth refreshes | Accepted |
| D-028 | 2026-11-28 | Auth screens are top-level routes outside the tab shell; every shell route requires a session | Planned in ARCHITECTURE.md; no public tabs yet | Accepted |
| D-029 | 2026-11-28 | Add `image_picker` and `video_player` (Flutter team packages) | Picking gallery media and playing video need platform plugins; no lighter option | Accepted (Milestone 04) |
| D-030 | 2026-11-28 | Clients read posts only via `get_feed()` and create them only via `create_post()` (`security definer`); no direct table writes | `author_id` never leaves the database; author is always `auth.uid()`; post and media are created atomically | Accepted |
| D-031 | 2026-11-28 | Posts are immutable from the client (no update/delete yet) | Anonymity cannot be changed after posting | Accepted |
| D-032 | 2026-11-28 | Private `post-media` bucket, random object paths, 1-hour signed URLs; signed-in users read attached media | No public URLs; paths do not reveal the uploader | Accepted |
| D-033 | 2026-11-28 | Feed is global (all signed-in users); `posts.institution_id` stored for later filtering | Users without a matched institution must still post and read | Accepted |
| D-034 | 2026-11-28 | Keyset pagination on `(created_at, id)`, 20 per page | Stable under inserts, uses `posts_feed_idx` | Accepted |
| D-035 | 2026-11-28 | Votes and comments are written only through `security definer` RPCs (`set_post_vote`, `add_post_comment`, `delete_post_comment`) and read through `get_feed()` / `get_post_comments()`; tables allow own-row `select` only | Same model as D-030: actor is always `auth.uid()`; `author_id`/`user_id` never leave the database | Accepted (Milestone 05) |
| D-036 | 2026-11-28 | `set_post_vote` takes the target state (`1`, `-1`, `0`) rather than a "toggle" | Idempotent, so retries and repeated taps can't flip a vote twice | Accepted |
| D-037 | 2026-11-28 | Engagement totals are computed from indexed aggregates in `get_feed()`; no counter columns | Always consistent; per page cost is bounded (max 50 posts) | Accepted (revisit if feed latency grows) |
| D-038 | 2026-11-28 | One reply level enforced in the database (trigger + composite FK for same-post parents) | Rules hold even for privileged writes, not only in Flutter | Accepted |
| D-039 | 2026-11-28 | Deleting a comment is a soft delete; a deleted parent shows as "Comment deleted" while it has replies | Keeps other users' replies in context | Accepted |
| D-040 | 2026-11-28 | `EngagementRepository` is a separate interface next to `PostsRepository` | Leaves M04 post code and its fakes unchanged | Accepted |
| D-041 | 2026-11-28 | Comments always show the commenter's profile name; no anonymous comments and no "post author" badge | Avoids linking an anonymous post to its author | Accepted |
| D-042 | 2026-11-28 | Map: `flutter_map` (BSD-3) + `latlong2`; raster tiles from a configurable `MAP_TILE_URL`, OpenStreetMap by default | No API key or paid SDK; works on web, Android and iOS. OSM's free servers are for light use only, so production should switch to a hosted provider (MapTiler, Stadia, etc.) | Accepted |
| D-043 | 2026-11-28 | Location: `geolocator`, one-off low-accuracy read on request; coarse permission only; position never sent except as the sort centre of a query, never stored | Activities are mapped, not students; no tracking or history | Accepted |
| D-044 | 2026-11-28 | Activity coordinates are plain `latitude`/`longitude` columns with a btree index; distance via haversine in SQL; no PostGIS | PostGIS is installed on the project but its schema is unverified, and a wrong guess breaks the migration. Bounds queries at this scale do not need it; can move to PostGIS later | Accepted |
| D-045 | 2026-11-28 | Activities are written only through RPCs and read through `get_activities_in_bounds()`/`get_activity()`, which return the host display name and `is_mine`, never `host_id` | Same model as posts (D-035) | Accepted |
| D-046 | 2026-11-28 | Live updates: an `AFTER INSERT/UPDATE` trigger calls `realtime.send({id, op})` on the private topic `activities`; RLS on `realtime.messages` lets only signed-in users receive it; clients reload the viewport (debounced) | Postgres Changes would need a public SELECT policy exposing `host_id`; the signal carries no activity data | Accepted |
| D-047 | 2026-11-28 | Lifecycle phase computed from server `now()` and stored `starts_at`/`ends_at`/`status`; no end time means 3 hours; max 7 days; activities cannot be deleted, only cancelled | Server-side truth without a scheduled job; cancelled stays visible on its details page | Accepted |
| D-048 | 2026-11-29 | Pods are public (discoverable, open to join) or private (invitation only); visibility fixed at creation; multiple universities, no institution restriction | Owner decision for M07 | Accepted |
| D-049 | 2026-11-29 | Roles owner/admin/member; exactly one owner (partial unique index); owner cannot leave; ownership transfer deferred; only the owner changes roles; admins remove members only | Owner decision; rules enforced in SQL functions | Accepted |
| D-050 | 2026-11-29 | 500 current members per pod, enforced by a trigger that locks the pod row, so concurrent joins and invite acceptances cannot exceed it | Owner decision; holds even for privileged writes | Accepted |
| D-057 | 2026-11-29 | Every membership/invite-changing function locks in one order: pod row (`for no key update`) → membership rows → invite rows | Overlapping joins, acceptances, removals and role changes queue instead of deadlocking; `no key update` does not block FK checks, so message sends are not held up | Accepted |
| D-051 | 2026-11-29 | Invites target a registered, email-confirmed account by exact email (case-insensitive), matched on the server; `invite_to_pod()`/`revoke_pod_invite()` return nothing in every case | No account enumeration; no user directory; no public links in v1 | Accepted |
| D-052 | 2026-11-29 | Messages (public and private pods) and member lists are readable only by current members; clients receive display names, `is_mine`/`is_me` and member handles, never user ids or emails | Owner decision; same model as posts (D-035) | Accepted |
| D-053 | 2026-11-29 | Removal sets `removed_at`: access ends at once and the user cannot rejoin a public pod alone; an owner/admin can invite them back. Leaving deletes the membership | Moderation sticks; leaving stays reversible | Accepted |
| D-054 | 2026-11-29 | Pod live updates: triggers send `{id, op}` (no text) on the private topic `pod:<pod_id>`; RLS on `realtime.messages` admits current members only via `can_receive_pod_topic()`; clients reload via `get_pod_messages()` | Removed members get no content even on a stale channel | Accepted |
| D-055 | 2026-11-29 | Message deletion is a soft delete by the author, an admin or the owner; shown as "Message deleted" | Same pattern as comments (D-039) | Accepted |
| D-056 | 2026-11-29 | From M07, milestones go through a feature branch and PR into `main` | Owner decision; follows DEVELOPMENT_SOP | Accepted |

New technologies or dependencies require approval and a new row here.
