# Architecture

## Overview
Feature-first Flutter app with a thin three-layer split per feature. Riverpod
provides dependency injection and state; GoRouter owns navigation; Supabase is
the backend.

```
lib/
  main.dart                 Entry point: reads config, optional Supabase init, ProviderScope
  app/
    app.dart                VasitiApp (MaterialApp.router)
    router.dart             createRouter(), routerProvider, AppRoutes (paths + names)
    shell/app_shell.dart    AppShell: tab destinations + system-back handling
    theme/app_theme.dart    Light/dark Material 3 themes
  core/
    config/app_config.dart  AppConfig (dart-define values) + appConfigProvider
    constants/              App-wide constants
    errors/                 Failure/exception types (future)
    services/               Infrastructure (SupabaseService)
    utils/                  Pure helpers
  shared/
    widgets/                Reusable UI (AdaptiveNavigationScaffold, PlaceholderView)
    models/                 Cross-feature models
  features/<feature>/
    data/                   Supabase queries, DTOs, repository implementations
    domain/                 Entities and repository interfaces
    presentation/           Screens, widgets, Riverpod controllers
supabase/
  migrations/               Versioned SQL (schema, RLS policies)
  functions/                Edge Functions (server-side, may use service role)
```

Features: `auth`, `home`, `around_you`, `pods`, `profile`, `posts`,
`comments`, `notifications`.

## Decisions explained
- **Feature-first folders** keep each product area self-contained, so work on
  Pods does not touch Home, and folders map directly to the product's tabs.
- **data / domain / presentation** separates Supabase details from UI. Screens
  depend on repository interfaces, which makes them testable with fakes.
  For very simple features the `domain` layer may stay thin; do not add
  abstraction without a reason.
- **`core` vs `shared`**: `core` is non-UI infrastructure; `shared` is reusable
  UI and models used by more than one feature.
- **Configuration via `--dart-define-from-file`**: values are compiled in, no
  extra package is needed, and `.env` stays out of git and out of the asset bundle.
- **Optional Supabase init**: `SupabaseService.initializeIfConfigured` skips
  initialization when no credentials are provided, so the app and tests run
  without a backend.
- **Router as a provider**: auth state drives redirects (see "Authentication").

## Navigation
GoRouter with one `StatefulShellRoute.indexedStack` and four branches. Each
branch has its own navigator, so its widget tree and scroll position are kept
alive while another tab is shown.

| Tab | Route name (`AppRoutes`) | Path | Screen (feature) |
| --- | --- | --- | --- |
| Home | `home` | `/home` | `HomeScreen` (`features/home`) |
| Around You | `aroundYou` | `/around-you` | `AroundYouScreen` (`features/around_you`) |
| Pods | `pods` | `/pods` | `PodsScreen` (`features/pods`); children `new`, `:podId`, `:podId/info`, `:podId/edit` |
| Me | `me` | `/me` | `MeScreen` (`features/profile`) |

- `/` redirects to `/home`; the app starts on Home.
- Navigate with `context.goNamed(AppRoutes.pods)`; avoid hard-coded paths.
- Tapping the already-selected tab resets that branch to its initial location.
- System back: pops inside the current branch first (once branches have
  sub-routes); on a non-Home tab with nothing to pop it switches to Home; on
  Home it exits the app (`AppShell` uses `PopScope`).
- `AdaptiveNavigationScaffold` (shared, router-agnostic) shows a Material 3
  `NavigationBar` below 600 dp width and a `NavigationRail` at 600 dp and above.
- New tab sub-pages go inside the matching `StatefulShellBranch`; full-screen
  flows (e.g. auth, composer) should be top-level routes outside the shell.

## Authentication
Email one-time code (OTP) via Supabase Auth.

| Layer | Files (`features/auth`) |
| --- | --- |
| domain | `AuthUser`, `AuthStatus`, `AuthFailure`, `AuthRepository`, validators |
| data | `SupabaseAuthRepository` (maps `AuthException` → `AuthFailure`), `UnconfiguredAuthRepository`, `authRepositoryProvider` |
| presentation | `authStateProvider`, `authStatusProvider`, `EmailOtpController`, `SplashScreen`, `SignInScreen`, `VerifyOtpScreen` |

Routes (outside the tab shell):

| Name | Path | Screen |
| --- | --- | --- |
| `splash` | `/splash` | `SplashScreen` |
| `signIn` | `/sign-in` | `SignInScreen` |
| `verifyOtp` | `/sign-in/verify?email=` | `VerifyOtpScreen` (redirects to sign-in without `email`) |

Redirect rules (`authRedirect` in `router.dart`):
- `unknown` (session not restored yet) → `/splash`.
- `unauthenticated` → `/sign-in` unless already in the sign-in flow. All tabs are protected.
- `authenticated` → leaves splash / sign-in for `/home`.

`routerProvider` creates the router once and bridges `authStatusProvider` into a
`ValueNotifier` used as `refreshListenable`, so auth changes re-run redirects
without rebuilding the router. Sessions are persisted and refreshed by
`supabase_flutter`. Without credentials `UnconfiguredAuthRepository` is used:
the user stays signed out and sign-in shows "not configured".

Profile foundation (`features/profile`): `Profile`, `ProfileRepository`,
`SupabaseProfileRepository` (reads `profiles` + institution name) and
`myProfileProvider`, shown on the Me tab. See `DATABASE_SCHEMA.md`.

## Posts and Home feed (Milestone 04)
| Layer | Files (`features/posts`) |
| --- | --- |
| domain | `Post`, `PostMedia`, `FeedCursor`, `PostDraft`, `MediaAttachment`, `PostRules` (limits, validation), `PostFailure`, `PostsRepository`, `MediaPicker` |
| data | `SupabasePostsRepository` (RPCs + storage), `UnconfiguredPostsRepository`, `ImagePickerMediaPicker`, `postsRepositoryProvider`, `mediaPickerProvider` |
| presentation | `FeedController` (`feedProvider`), `CreatePostController`, `PostCard`, `PostMediaView`, `CreatePostScreen` |

`HomeScreen` (`features/home`) renders `feedProvider`. The "New post" button
pushes `createPost` (`/compose`, a top-level route outside the tab shell, so it
covers the navigation bar); on success it pops `true` and Home refreshes.

Create flow: validate draft → upload each file to `post-media/<random>/<n>.<ext>`
(progress per file) → `create_post()` RPC → on failure, uploaded files are removed.
Feed flow: `get_feed()` RPC → batch signed URLs (1 hour) → `Post` list.
Byte-level upload progress is not available from `supabase_flutter`.

## Post engagement (Milestone 05)
| Layer | Files (`features/posts`) |
| --- | --- |
| domain | `Vote`, `VoteTally` (on `Post.votes`), `Post.commentCount`, `PostComment`, `CommentThread`, `CommentCursor`, `CommentRules`, `EngagementRepository` |
| data | `SupabaseEngagementRepository` (RPCs), `UnconfiguredEngagementRepository`, `engagementRepositoryProvider` |
| presentation | `FeedController.vote` / `adjustCommentCount`, `CommentsController` (`commentsProvider`, auto-dispose family by post id), `EngagementBar` in `PostCard`, `CommentsScreen` |

`EngagementRepository` is separate from `PostsRepository`, so the M04 post
interface is unchanged. Engagement totals arrive with each feed page from
`get_feed()` (no per-post requests).

Voting: `FeedController.vote` computes the next state with `Vote.next`, shows it
immediately, sends it with `set_post_vote`, then applies the server totals.
On failure it restores the previous tally (or drops the post if it was deleted)
and the error is shown in a snack bar. Taps on a post whose vote is still being
saved are ignored.

Comments: the comment button pushes `postComments` (`/posts/:postId/comments`,
top-level route outside the shell). `CommentsController` loads top-level
comments oldest first (20 per page, "Load more"), groups replies under their
parent, validates before sending, ignores a second send while one is in flight,
and updates the feed card's comment count after adding or deleting.

## Around You activity map (Milestone 06)
`features/around_you`:
- **domain:** `Activity` (with `phaseAt(now)` and `canManageAt(now)`), `GeoPoint`,
  `GeoBounds` (antimeridian-aware), `ActivityDraft`, `ActivityRules` (client copy of
  the server checks), `ActivityFailure`, `ActivitiesRepository` (including
  `signals()`), `LocationService`.
- **data:** `SupabaseActivitiesRepository` (RPCs plus one private Realtime
  channel), `UnconfiguredActivitiesRepository`, `GeolocatorLocationService`,
  `activitiesRepositoryProvider`, `locationServiceProvider`, `clockProvider`.
- **presentation:** `ActivitiesMapController` (`activitiesMapProvider`,
  auto-dispose), `ActivityFormController`, `AroundYouScreen`,
  `ActivityDetailsScreen`, `ActivityFormScreen`, `ActivityPreview`,
  `ActivityCard`, map helpers in `activity_map.dart`.

Flow: the map reports its visible bounds on every camera change;
`ActivitiesMapController` debounces (400 ms) and calls
`get_activities_in_bounds()` sorted around the user's shared position if it
is in view, otherwise the map centre. Realtime signals (`ActivityChanged`)
and reconnects (`ActivitiesResync`) go through the same debounce, so a burst
of duplicates costs one query. A one-minute timer drops activities that have
ended. Creating, editing or cancelling bumps `activitiesChangedProvider` so the
map reloads before the Realtime event arrives.

Routes (top level, outside the shell): `createActivity` (`/activities/new?lat=&lng=`),
`activityDetails` (`/activities/:activityId`), `editActivity` (`.../edit`).

Location: nothing is requested on open. If permission was already granted,
the map centres on the user once; "Show my location" asks for permission and
reads the position once at low accuracy. Denial shows a message and the map
keeps working. The position is kept in memory only.

Map tiles: `ActivityMapTiles` uses `AppConfig.mapTileUrl` (`MAP_TILE_URL`) and
shows the required attribution; an empty value hides tiles (used in tests).

## Pods (Milestone 07)
- Domain: `Pod`, `PodMember`, `PodInvite`, `PodMessage`, `PodDraft`, `PodRules`
  (limits and role checks mirrored from SQL), `PodFailure`, `PodsRepository`.
- Data: `SupabasePodsRepository` calls the pod RPCs and opens one private Realtime
  channel per open chat (`pod:<pod_id>`), turning broadcasts into `PodSignal`s
  (`PodMessageChanged`, `PodMembersChanged`, `PodResync`).
  `UnconfiguredPodsRepository` fails with `notConfigured`.
- Presentation: `myPodsProvider`, `podInvitesProvider`, `podProvider`,
  `podMembersProvider`, `DiscoverPodsController` (search, keyset paging),
  `PodChatController` (newest-first paging, optimistic send with rollback, soft
  delete, live upserts; a `notMember` reply or a membership change that drops the
  user switches the chat to an error state), `PodActions` (create, edit, join,
  leave, invite, revoke, respond, remove, set role; refreshes affected providers).
- Pod screens live inside the Pods branch, so the tab bar stays visible.
- Security: the app never sees user ids or emails. Invites always show the same
  message. All access checks are in SQL; Flutter checks only hide controls.

## Runtime flow
1. `main()` builds `AppConfig.fromEnvironment()`.
2. If configured, `Supabase.initialize(url, publishableKey)` (restores any saved session).
3. `ProviderScope` overrides `appConfigProvider` with the config.
4. `VasitiApp` watches `routerProvider`; the auth redirect sends the user to
   sign-in or into `AppShell` at `/home`.

## Not yet built
Profile editing, comment/post editing, post deletion and post moderation. Pods v2
items (ownership transfer, deletion, attachments, unread counts, notifications).
