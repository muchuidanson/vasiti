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

New technologies or dependencies require approval and a new row here.
