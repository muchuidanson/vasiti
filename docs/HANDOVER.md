# Handover

_Last updated: 2026-11-28 — end of Milestone 01._

## Current state
- Runnable Flutter app showing a placeholder **Vasiti** welcome screen with a
  "Backend configured / not configured" indicator.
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
| `flutter test` | 4/4 passed |
| `flutter build web` | OK |
| Android build | **Not tested** — no Android SDK on the build machine |
| iOS build | **Not tested** — requires macOS/Xcode |

## Known issues / blockers
1. GitHub repo `Mdanson-code/vasiti` was **public** at setup time; it must be
   switched to private by the owner (Settings → Danger Zone → Change visibility).
2. Android and iOS builds are unverified.
3. Bundle id `com.vasiti.vasiti` is provisional (D-014).
4. Brand design (colors, logo, icon) not provided.
5. Product open questions listed in `PRODUCT_REQUIREMENTS.md`.

## How to continue
1. Read `AGENTS.md`, `docs/DEVELOPMENT_SOP.md`, `docs/ARCHITECTURE.md`.
2. `flutter pub get && flutter test` to confirm a green baseline.
3. Start the next approved milestone in `docs/TASKS.md` (Milestone 02 is
   proposed, not yet approved).
