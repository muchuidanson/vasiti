# Changelog

All notable changes to this project are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/).

## [Unreleased]

### Added — Milestone 01: Project Foundation
- Flutter app `vasiti` (Android, iOS, web) with display name "Vasiti".
- Dependencies: `flutter_riverpod`, `go_router`, `supabase_flutter`.
- Riverpod `ProviderScope`, GoRouter `routerProvider`, Material 3 light/dark theme.
- Placeholder `WelcomeScreen` showing backend configuration status.
- Environment config via `--dart-define-from-file`; optional Supabase init.
- Feature-first folder structure, `supabase/` folders, `.env.example`, hardened `.gitignore`.
- Project documentation in `docs/`, `README.md`, `AGENTS.md`.
- Widget and unit tests for app boot and configuration.
