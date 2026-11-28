# Changelog

All notable changes to this project are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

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
