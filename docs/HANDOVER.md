# Handover

_Last updated: 2026-11-28 — end of Milestone 02._

Repository: https://github.com/Mdanson-code/vasiti (private, branch `main`).

## Current state
- Runnable Flutter app with a four-tab navigation shell: **Home**, **Around
  You**, **Pods**, **Me** (GoRouter `StatefulShellRoute.indexedStack`). Each tab
  is a placeholder screen. See "Navigation" in `ARCHITECTURE.md`.
- Bottom `NavigationBar` on phones, `NavigationRail` at ≥ 600 dp width.
- Riverpod, GoRouter and a Material 3 theme are wired up.
- Supabase is **optional**: initialized only when `SUPABASE_URL` and
  `SUPABASE_PUBLISHABLE_KEY` are passed via `--dart-define-from-file=.env`.
- No Supabase project, database, tables or credentials exist.
- No social features are implemented.

## Toolchain used
Flutter 3.50.1 (stable), Dart 3.14.0, on Linux.

## Verification
| Check | Result |
| --- | --- |
| `flutter pub get` | OK |
| `dart format .` | OK |
| `flutter analyze` | No issues |
| `flutter test` | 10/10 passed |
| `flutter build web` | OK |
| Android build | **Not tested** — no Android SDK on the build machine |
| iOS build | **Not tested** — requires macOS/Xcode |

## Known issues / blockers
1. Android and iOS builds are unverified.
2. Bundle id `com.vasiti.vasiti` is provisional (D-014).
3. Brand design (colors, logo, icon) not provided.
4. Product open questions listed in `PRODUCT_REQUIREMENTS.md`.

## How to continue
1. Read `AGENTS.md`, `docs/DEVELOPMENT_SOP.md`, `docs/ARCHITECTURE.md`.
2. `flutter pub get && flutter test` to confirm a green baseline.
3. Start the next approved milestone in `docs/TASKS.md` (Milestone 03 is
   proposed, not yet approved).
