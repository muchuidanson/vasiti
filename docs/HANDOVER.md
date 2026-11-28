# Handover

_Last updated: 2026-11-28 — end of Milestone 03._

Repository: https://github.com/Mdanson-code/vasiti (private, branch `main`).

## Current state
- Runnable Flutter app with a four-tab navigation shell: **Home**, **Around
  You**, **Pods**, **Me** (GoRouter `StatefulShellRoute.indexedStack`). Each tab
  is a placeholder screen. See "Navigation" in `ARCHITECTURE.md`.
- Bottom `NavigationBar` on phones, `NavigationRail` at ≥ 600 dp width.
- Riverpod, GoRouter and a Material 3 theme are wired up.
- **Email OTP authentication** (Milestone 03): splash → sign-in → verify code →
  tabs; all tabs require a session; sign-out on the Me tab. See
  "Authentication" in `ARCHITECTURE.md`.
- Supabase project: `https://ziobbznlpmyuiqwpltek.supabase.co`. Credentials
  live only in a local, git-ignored `.env` (`SUPABASE_URL`,
  `SUPABASE_PUBLISHABLE_KEY`), passed via `--dart-define-from-file=.env`.
  Without them the app runs and shows "Backend not configured" on sign-in.
- Migration `supabase/migrations/20261128180000_profiles_and_institutions.sql`
  is written and tested locally but **not yet applied** to the Supabase project.
- No social features are implemented.

## Toolchain used
Flutter 3.50.1 (stable), Dart 3.14.0, on Linux.

## Verification
| Check | Result |
| --- | --- |
| `flutter pub get` | OK |
| `dart format .` | OK |
| `flutter analyze` | No issues |
| `flutter test` | 28/28 passed |
| Migration on local PostgreSQL 15 (stub `auth` schema) | OK, RLS checked |
| Live sign-in against Supabase | **Not tested** — migration and email template not applied yet |
| `flutter build web` | OK |
| Android build | **Not tested** — no Android SDK on the build machine |
| iOS build | **Not tested** — requires macOS/Xcode |

## Known issues / blockers
1. Android and iOS builds are unverified.
2. Bundle id `com.vasiti.vasiti` is provisional (D-014).
3. Brand design (colors, logo, icon) not provided.
4. Product open questions listed in `PRODUCT_REQUIREMENTS.md`.
5. Owner setup still needed (see Milestone 03 in `TASKS.md`): apply the
   migration (SQL Editor), add `{{ .Token }}` to the "Magic Link" and
   "Confirm signup" email templates, configure custom SMTP (the built-in sender
   only delivers to project team members and is rate-limited), add institutions.
6. Supabase returns the same error for wrong and expired codes, so the app
   shows one combined "invalid or expired" message.

## How to continue
1. Read `AGENTS.md`, `docs/DEVELOPMENT_SOP.md`, `docs/ARCHITECTURE.md`.
2. `flutter pub get && flutter test` to confirm a green baseline.
3. Start the next approved milestone in `docs/TASKS.md` (none approved yet).
