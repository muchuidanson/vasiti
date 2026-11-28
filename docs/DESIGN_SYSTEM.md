# Design System

Status: **baseline only.** No brand guidelines have been provided yet.

## Current implementation
- Material 3 (`useMaterial3: true`) via `material_ui` (Flutter 3.50 default).
- Color scheme generated from a temporary seed color `#3F51B5` in
  `lib/app/theme/app_theme.dart`.
- Light and dark themes; system setting decides.
- Default Material typography.

## Rules
- Read colors and text styles from `Theme.of(context)`; no hard-coded colors
  in widgets.
- Spacing on a 4/8 px scale (8, 16, 24, 32).
- Reusable components go in `lib/shared/widgets/`.
- Respect accessibility: sufficient contrast, scalable text, semantic labels
  on icons.

## Pending (needs product/design input)
- Brand colors, logo, app icon and splash screen.
- Typography (custom fonts).
- Component library for posts, pins, pods and profiles.
