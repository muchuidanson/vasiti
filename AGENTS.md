# Agent / Contributor Guide

This file is tool-agnostic and applies to any human or AI contributor.

1. Read `docs/HANDOVER.md` first, then `docs/TASKS.md`.
2. Follow `docs/DEVELOPMENT_SOP.md` (workflow, code rules, security rules).
3. Stack is locked (see `docs/DECISIONS.md`). Do not add or swap
   technologies or dependencies without recorded approval.
4. Before committing, all of these must pass:
   `flutter pub get && dart format . && flutter analyze && flutter test`.
5. Never commit secrets. Never put the Supabase service-role key in the app.
6. Update `docs/TASKS.md`, `docs/HANDOVER.md` and `docs/CHANGELOG.md`
   at the end of every milestone or session.
