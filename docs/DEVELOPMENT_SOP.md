# Development SOP

## Workflow
1. Work only on the approved milestone (see `TASKS.md`).
2. Branch from `main`: `feature/<short-name>` or `fix/<short-name>`.
3. Keep changes small and focused; one concern per commit.
4. Open a pull request to `main`; describe what changed and how it was verified.
5. At milestone end, update `TASKS.md`, `HANDOVER.md` and `CHANGELOG.md`.

## Required checks (must pass before commit/PR)
```bash
flutter pub get
dart format .
flutter analyze      # zero issues
flutter test         # all green
```

## Code rules
- Follow `analysis_options.yaml` (`flutter_lints`).
- Feature-first structure; see `ARCHITECTURE.md`.
- `presentation` may depend on `domain`; `data` implements `domain`.
  Features must not import each other's `data` layer.
- State via Riverpod providers only; no global mutable singletons
  other than the Supabase client managed by `supabase_flutter`.
- Navigation via GoRouter routes declared in `lib/app/router.dart`.
- Add tests for new logic and widgets.
- Comments only where intent is not obvious.

## Dependencies
- The stack is locked. New packages require approval and an entry in
  `DECISIONS.md`.
- Add packages with `flutter pub add` so versions are resolved, not guessed.
- Commit `pubspec.lock` (this is an application).

## Security rules
- Never commit `.env` or any real credential. Use `.env.example` as the template.
- The Flutter app may only hold the Supabase URL and publishable/anon key.
- The service-role key is used only in trusted server contexts
  (Edge Functions secrets, CI secrets) — never in the app or repo.
- Every table exposed to clients must have RLS enabled with explicit policies
  (see `DATABASE_SCHEMA.md`).
- Database changes go through versioned SQL files in `supabase/migrations/`.

## Commit messages
Imperative, concise summary line (e.g. `Add router provider`), optional body.
