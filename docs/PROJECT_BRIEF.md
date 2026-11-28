# Project Brief

## Summary
Vasiti is a mobile-first student social networking and campus discovery
application.

## Core areas
- **Home** — social feed with posts, photos, videos and anonymous posting.
- **Around You** — campus discovery, live status pins and nearby activity.
- **Pods** — student communities and group conversations.
- **Me** — profiles, badges and student identity.

## Audience
Students. (Target campuses, regions and eligibility rules are not yet defined —
see open questions in `PRODUCT_REQUIREMENTS.md`.)

## Technology
Flutter + Dart client, Riverpod for state, GoRouter for navigation, Supabase
(PostgreSQL, Auth, Storage, Realtime, Edge Functions) as the backend, accessed
through `supabase_flutter`. Source control on GitHub.

## Delivery approach
Work is delivered in milestones. Each milestone is scoped, verified
(format/analyze/test), committed and documented before the next begins, and
requires explicit approval to start.
