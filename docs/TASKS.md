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

## Milestone 03 — Proposed (awaiting approval)
Not started. Proposed: Supabase project connection + authentication foundation
(needs product answers on sign-in methods and student verification first).

## Backlog (needs product decisions — see PRODUCT_REQUIREMENTS.md open questions)
- [ ] Create Supabase project (owner) and supply URL + publishable key locally
- [ ] Authentication and student identity verification
- [ ] Database schema + RLS migrations
- [ ] Home feed, posts, media, anonymous posting
- [ ] Comments
- [ ] Around You (location, status pins)
- [ ] Pods (communities, group chat)
- [ ] Profiles and badges
- [ ] Notifications
- [ ] Brand design system, app icon, splash
- [ ] CI (GitHub Actions running format/analyze/test)
