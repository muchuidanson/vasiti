# Tasks

Legend: [x] done · [ ] not started · [~] in progress · [!] blocked

## Milestone 01 — Project Foundation
- [x] Connect workspace to GitHub repo `Mdanson-code/vasiti`, branch `main`
- [x] Repository visibility set to **private** (changed by owner)
- [x] Inspect toolchain (Flutter 3.50.1 / Dart 3.14.0)
- [x] Create Flutter app in repo root (`vasiti`, display name "Vasiti", Android/iOS/web)
- [x] Add `flutter_riverpod`, `go_router`, `supabase_flutter` (resolver-chosen versions)
- [x] Create feature-first folder structure and `supabase/`, `assets/`, `docs/`
- [x] Write documentation set (`README.md`, `AGENTS.md`, `docs/*`)
- [x] Entry point, Riverpod, GoRouter, theme, placeholder welcome screen
- [x] App runs without Supabase credentials
- [x] `.env.example`, `.gitignore` hardening, RLS requirements documented
- [x] `flutter pub get`, `dart format .`, `flutter analyze`, `flutter test` pass
- [x] `flutter build web` succeeds
- [ ] Android build/run — not verified (no Android SDK on the build machine)
- [ ] iOS build/run — not verified (requires macOS/Xcode)
- [x] Commit and push

## Milestone 02 — Application Navigation Shell
- [x] `StatefulShellRoute.indexedStack` with four persistent branches
- [x] Named route per destination (`home`, `aroundYou`, `pods`, `me`); `/` → `/home`
- [x] Placeholder screens: Home, Around You, Pods, Me
- [x] Reusable adaptive navigation (bottom bar < 600 dp, rail ≥ 600 dp), theme colours only
- [x] Tab state preserved; re-tapping a tab resets it to its root
- [x] System back: non-Home tab → Home; Home → exit
- [x] Tests: initial route, all tabs, named routes, selected tab, state preservation, back, wide layout
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Milestone 03 — Authentication Foundation
- [x] Supabase project connected through existing `.env` / `--dart-define-from-file` config
- [x] Email OTP request (`signInWithOtp`) and verification (`verifyOTP`, type `email`)
- [x] Riverpod auth state (`authStateProvider`, `authStatusProvider`); session persisted by `supabase_flutter`
- [x] Sign-out (Me tab)
- [x] Auth-aware routing: splash while restoring, sign-in flow outside the shell, all tabs protected
- [x] Screens: splash, sign-in (email), verify code (resend cooldown, change email)
- [x] Errors: validation, invalid/expired code, rate limit, network, disabled provider, delivery, not configured
- [x] Migration: `profiles` (1:1 with `auth.users`), `institutions`, `institution_domains`, RLS, sync trigger
- [x] Configurable institutional-domain matching (no hardcoded university)
- [x] Migration tested on local PostgreSQL 15 with a stub `auth` schema
- [x] Tests: validators, error mapping, redirects, auth state, OTP controller, full sign-in/sign-out flow
- [x] `dart format .`, `flutter analyze`, `flutter test`, `flutter build web` pass
- [x] Migrations applied to the Supabase project via the Management API (2026-11-28)
- [x] Removed a pre-existing broken `on_auth_user_created` trigger that would have failed every sign-up
- [x] "Magic Link" and "Confirm signup" email templates now send the `{{ .Token }}` code
- [ ] **Owner:** configure custom SMTP before inviting real users
- [ ] **Owner:** add institutions and their email domains (dashboard / SQL)
- [ ] End-to-end sign-in with a real inbox — not verified by the agent (owner to try)
- [ ] Android / iOS run — not verified (no Android SDK; iOS needs macOS)

## Backlog (needs product decisions — see PRODUCT_REQUIREMENTS.md open questions)
- [ ] Student enrolment verification beyond institutional email (method not decided)
- [ ] Profile editing (display name, avatar)
- [ ] Admin tooling for institutions/domains
- [ ] Home feed, posts, media, anonymous posting
- [ ] Comments
- [ ] Around You (location, status pins)
- [ ] Pods (communities, group chat)
- [ ] Profiles and badges
- [ ] Notifications
- [ ] Brand design system, app icon, splash
- [ ] CI (GitHub Actions running format/analyze/test)
