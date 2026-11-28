# Vasiti

Vasiti is a student social networking and campus discovery app.

| Area | Purpose |
| --- | --- |
| **Home** | Social feed: posts, photos, videos and anonymous posting |
| **Around You** | Campus discovery, live status pins and nearby activity |
| **Pods** | Student communities and group conversations |
| **Me** | Profiles, badges and student identity |

> Status: **Milestone 07 — Pods v1 (in review).** Email OTP sign-in (M03), a
> Supabase-backed Home feed with text/photo/video and anonymous posts (M04),
> post voting, comments and one level of replies (M05), a live Around You
> map of student activities (M06), and Pods with group chat (M07, migration pending).
>
> Map tiles: set `MAP_TILE_URL` (an `{z}/{x}/{y}` raster URL template) for
> production; the default is OpenStreetMap's free tile servers, which allow
> light use only. No map API key is needed by default. Location permission is
> optional and only requested when the user taps "Show my location".

## Tech stack

Flutter · Dart · Riverpod · GoRouter · Supabase (PostgreSQL) via `supabase_flutter`.
See [docs/DECISIONS.md](docs/DECISIONS.md) for rationale.

## Requirements

- Flutter **3.50.1** (stable) / Dart **3.14.0** or newer compatible stable
- For Android: Android SDK + emulator/device. For iOS: macOS with Xcode.

## Getting started

```bash
flutter pub get
flutter run                      # runs without any backend credentials
```

### With Supabase

```bash
cp .env.example .env             # fill in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY
flutter run --dart-define-from-file=.env
```

Never put the Supabase **service-role** key in `.env` or anywhere in the app.

## Quality checks

```bash
dart format .
flutter analyze
flutter test
flutter build web
```

### Database migrations

SQL migrations live in `supabase/migrations/` and are applied by the project
owner in the Supabase SQL editor, oldest first. To test them locally against
plain PostgreSQL (14+) with stand-in Supabase schemas:

```bash
PGHOST=localhost PGUSER=postgres supabase/tests/run_local.sh
```

## Project layout

```
lib/
  app/            App widget, router, theme
  core/           Config, constants, errors, services, utils
  shared/         Reusable widgets and models
  features/       One folder per feature (data / domain / presentation)
supabase/         SQL migrations and Edge Functions
assets/           Images, fonts, etc.
test/             Automated tests
docs/             Product, architecture and process documentation
```

## Documentation

| Doc | Contents |
| --- | --- |
| [PROJECT_BRIEF](docs/PROJECT_BRIEF.md) | What Vasiti is and why |
| [PRODUCT_REQUIREMENTS](docs/PRODUCT_REQUIREMENTS.md) | Confirmed features and open questions |
| [ARCHITECTURE](docs/ARCHITECTURE.md) | Code structure and layering |
| [DEVELOPMENT_SOP](docs/DEVELOPMENT_SOP.md) | Development rules and workflow |
| [DATABASE_SCHEMA](docs/DATABASE_SCHEMA.md) | Schema plan and RLS requirements |
| [API_DOCUMENTATION](docs/API_DOCUMENTATION.md) | Backend API surface |
| [DESIGN_SYSTEM](docs/DESIGN_SYSTEM.md) | Theme and UI conventions |
| [DECISIONS](docs/DECISIONS.md) | Technology decision log |
| [TASKS](docs/TASKS.md) | Milestones and task status |
| [CHANGELOG](docs/CHANGELOG.md) | Release notes |
| [HANDOVER](docs/HANDOVER.md) | Current state for the next engineer/agent |
