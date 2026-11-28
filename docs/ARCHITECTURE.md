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
- **Router as a provider**: lets future auth state drive redirects via `ref`.

## Navigation
GoRouter with one `StatefulShellRoute.indexedStack` and four branches. Each
branch has its own navigator, so its widget tree and scroll position are kept
alive while another tab is shown.

| Tab | Route name (`AppRoutes`) | Path | Screen (feature) |
| --- | --- | --- | --- |
| Home | `home` | `/home` | `HomeScreen` (`features/home`) |
| Around You | `aroundYou` | `/around-you` | `AroundYouScreen` (`features/around_you`) |
| Pods | `pods` | `/pods` | `PodsScreen` (`features/pods`) |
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

## Runtime flow
1. `main()` builds `AppConfig.fromEnvironment()`.
2. If configured, `Supabase.initialize(url, publishableKey)`.
3. `ProviderScope` overrides `appConfigProvider` with the config.
4. `VasitiApp` watches `routerProvider`; `/` redirects to `/home` inside `AppShell`.

## Not yet built
Auth flow, data layers, and all social features. The four tab screens are
placeholders.
