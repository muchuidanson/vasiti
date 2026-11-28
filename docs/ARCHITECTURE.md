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
    router.dart             routerProvider (GoRouter) + AppRoutes
    theme/app_theme.dart    Light/dark Material 3 themes
  core/
    config/app_config.dart  AppConfig (dart-define values) + appConfigProvider
    constants/              App-wide constants
    errors/                 Failure/exception types (future)
    services/               Infrastructure (SupabaseService)
    utils/                  Pure helpers
  shared/
    widgets/                Reusable UI components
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

## Runtime flow
1. `main()` builds `AppConfig.fromEnvironment()`.
2. If configured, `Supabase.initialize(url, publishableKey)`.
3. `ProviderScope` overrides `appConfigProvider` with the config.
4. `VasitiApp` watches `routerProvider` and renders `/` → `WelcomeScreen`.

## Not yet built
Auth flow, bottom navigation shell (Home / Around You / Pods / Me), data
layers, and all social features.
