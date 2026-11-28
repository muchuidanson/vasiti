# Changelog

All notable changes to this project are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Added — Milestone 07: Pods v1
- Public and private pods with owner/admin/member roles, join/leave, email invites to
  registered accounts (generic response), text chat with live updates, member removal,
  role changes, message deletion, and a 500-member limit.
- `PodsScreen` (invites, my pods, discover with search and paging), `PodFormScreen`
  (`/pods/new`, `/pods/:podId/edit`), `PodChatScreen` (`/pods/:podId`), `PodInfoScreen`
  (`/pods/:podId/info`).
- `features/pods`: `Pod`, `PodVisibility`, `PodRole`, `PodMember`, `PodInvite`, `PodMessage`,
  `PodDraft`, `PodRules`, `PodFailure`, `PodsRepository`, Supabase/unconfigured repositories,
  `PodChatController`, `DiscoverPodsController`, `PodActions`.
- Migration `20261129000000_pods.sql` (not applied to live); SQL tests
  `supabase/tests/pods_test.sql` (RLS, roles, invites, removal, Realtime policy, limit,
  concurrent joins via `dblink`), plus lock-order and overlapping-operation tests (accept/join/
  remove/leave/role change/revoke/decline) proving a single pod → membership → invite lock order.
- Tests: `test/pods_test.dart`, `test/support/fake_pods_repository.dart` (144 tests total).

### Changed
- `docs/HANDOVER.md`: repository is now `muchuidanson/vasiti`; M05 and M06 migrations applied.

### Added — Milestone 06: Live Activity Map v1
- Around You is a live map of upcoming and live activities (`flutter_map` + `latlong2`), with
  a nearby strip, marker preview and `ActivityDetailsScreen` at `/activities/:activityId`.
- `ActivityFormScreen` at `/activities/new` and `/activities/:activityId/edit`: title,
  description, category, place name, location picked on a map, start and optional end time.
- Hosts can edit and cancel their own activities.
- Optional "Show my location" (`geolocator`): one-off, low-accuracy read; never stored.
- Live updates via a private Supabase Realtime broadcast topic `activities`.
- `features/around_you`: `Activity`, `GeoPoint`, `GeoBounds`, `ActivityDraft`, `ActivityRules`,
  `ActivityFailure`, `ActivitiesRepository`, `LocationService`, Supabase/unconfigured
  repositories, `ActivitiesMapController`, `ActivityFormController`.
- `AppConfig.mapTileUrl` (`MAP_TILE_URL`, defaults to OpenStreetMap tiles).
- Migration `20261128220000_activities.sql`; SQL tests `supabase/tests/activities_test.sql`
  (stubs gain a minimal `realtime` schema).
- Android `INTERNET` and `ACCESS_COARSE_LOCATION` permissions; iOS
  `NSLocationWhenInUseUsageDescription`.
- Tests: `test/activities_test.dart`, `test/support/fake_activities_repository.dart`.

### Added — Milestone 05: Post Engagement v1
- Up/down voting on `PostCard` (`EngagementBar`): net score, current vote, optimistic update with rollback.
- Comment count on posts and `CommentsScreen` at `/posts/:postId/comments` (route `postComments`):
  oldest first, replies under their parent, reply and delete actions, loading/empty/error states.
- `features/posts`: `Vote`, `VoteTally`, `PostComment`, `CommentThread`, `CommentCursor`,
  `CommentRules`, `EngagementRepository`, `SupabaseEngagementRepository`,
  `UnconfiguredEngagementRepository`, `engagementRepositoryProvider`, `CommentsController`.
- Migration `20261128210000_post_engagement.sql` (for the owner to run in the SQL editor).
- SQL tests `supabase/tests/` (`run_local.sh`, Supabase stubs, `post_engagement_test.sql`).
- Tests: `test/engagement_test.dart`, `test/support/fake_engagement_repository.dart`.

### Changed — Milestone 05
- `Post` gains `votes` and `commentCount` (default to none/0) and `copyWith`.
- `get_feed()` returns `upvotes`, `downvotes`, `score`, `my_vote`, `comment_count`.
- `FeedController` gains `vote` and `adjustCommentCount`; `PostFailureType` gains comment errors.

### Added — Milestone 04: Home Feed Foundation (Posts v1)
- Home feed (`HomeScreen`) backed by `get_feed()`: newest first, infinite scroll, pull-to-refresh,
  loading/empty/error states, `PostCard`, `PostMediaView` (image grid, tap-to-play video).
- `CreatePostScreen` at `/compose` (route `createPost`): text, up to 4 photos/videos,
  anonymous toggle, validation, upload progress.
- `features/posts`: `Post`, `PostDraft`, `PostRules`, `PostFailure`, `PostsRepository`,
  `MediaPicker`, `SupabasePostsRepository`, `ImagePickerMediaPicker`, `FeedController`,
  `CreatePostController`.
- Migration `20261128200000_posts_and_media.sql` (applied by the owner via the SQL editor, 2026-11-28).
- Packages `image_picker ^1.2.4`, `video_player ^2.14.1`.
- iOS `NSPhotoLibraryUsageDescription`.
- Tests: `test/posts_test.dart`, `test/support/fake_posts_repository.dart`.

### Added — Milestone 03: Authentication Foundation
- Email OTP sign-in: `SignInScreen`, `VerifyOtpScreen`, `SplashScreen` (`features/auth`).
- `AuthRepository` with `SupabaseAuthRepository` and `UnconfiguredAuthRepository` (no credentials).
- Riverpod `authStateProvider` / `authStatusProvider`; `EmailOtpController` for loading and errors.
- `AuthFailure` mapping of Supabase errors; user-facing messages.
- Auth-aware GoRouter redirects (`authRedirect`); routes `splash`, `signIn`, `verifyOtp`.
- Me tab shows email, institutional-email status and a sign-out button.
- Profile foundation: `Profile`, `ProfileRepository`, `SupabaseProfileRepository`, `myProfileProvider`.
- Migration `20261128180000_profiles_and_institutions.sql`: `profiles`, `institutions`,
  `institution_domains`, RLS policies, `institution_for_email()`, auth-user sync trigger.
- Migration `20261128190000_drop_legacy_new_user_trigger.sql`: removes a broken pre-existing
  sign-up trigger and the `anon` select grant.
- Tests: `test/auth_test.dart`, `test/support/fake_auth_repository.dart`.

### Changed
- `createRouter` now requires an `authStatus` listenable; `routerProvider` feeds it from Riverpod.
- `MeScreen` replaced its placeholder with account details.

### Added — Milestone 02: Application Navigation Shell
- GoRouter `StatefulShellRoute.indexedStack` with four named branches: Home, Around You, Pods, Me.
- Placeholder screens: `HomeScreen`, `AroundYouScreen`, `PodsScreen`, `MeScreen`.
- Reusable `AdaptiveNavigationScaffold` (bottom bar on phones, rail on wide screens) and `PlaceholderView`.
- System back handling: non-Home tab returns to Home; Home exits.
- Navigation tests (initial route, all tabs, named routes, state preservation, back behaviour, wide layout).

### Removed
- Milestone 01 `WelcomeScreen` and its backend-status chip (superseded by the shell).

### Added — Milestone 01: Project Foundation
- Flutter app `vasiti` (Android, iOS, web) with display name "Vasiti".
- Dependencies: `flutter_riverpod`, `go_router`, `supabase_flutter`.
- Riverpod `ProviderScope`, GoRouter `routerProvider`, Material 3 light/dark theme.
- Placeholder `WelcomeScreen` showing backend configuration status.
- Environment config via `--dart-define-from-file`; optional Supabase init.
- Feature-first folder structure, `supabase/` folders, `.env.example`, hardened `.gitignore`.
- Project documentation in `docs/`, `README.md`, `AGENTS.md`.
- Widget and unit tests for app boot and configuration.
