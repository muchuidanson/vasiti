# Database Schema

Backend: Supabase (PostgreSQL). **No database or tables exist yet.**
No Supabase project has been created in Milestone 01.

## Conventions (to apply when schema work begins)
- All schema changes are SQL migrations in `supabase/migrations/`, created with
  the Supabase CLI (`supabase migration new <name>`), and reviewed in PRs.
- Tables in `public` schema, `snake_case`, plural names.
- Primary keys `uuid` (`gen_random_uuid()`); user-owned rows reference
  `auth.users(id)`.
- `created_at timestamptz not null default now()`; `updated_at` where mutable.

## Row Level Security (RLS) requirements
These are mandatory for every table reachable by the client:

1. `alter table ... enable row level security;` on **every** table in an exposed
   schema, in the same migration that creates the table.
2. Default deny: no policy means no access. Add explicit policies per operation
   (`select`, `insert`, `update`, `delete`).
3. Ownership checks use `auth.uid()`, e.g.
   `using (author_id = auth.uid())` / `with check (author_id = auth.uid())`.
4. Anonymous posts must still store the real author for moderation and RLS,
   but the author must never be returned to other users (expose via a view or
   RPC that omits the author column; exact visibility rules are an open question).
5. Group-scoped data (Pods) must check membership in policies.
6. Location data (Around You) must be limited to what the user consented to share.
7. Storage buckets need policies equivalent to their tables.
8. The service-role key bypasses RLS; it is used only in Edge Functions or
   trusted tooling, never in the Flutter app.
9. Every policy change should be tested (e.g. with pgTAP or SQL tests) before release.

## Planned entities (not designed yet)
Profiles, posts, media, comments, pods, pod memberships, messages, status pins,
badges, notifications. Columns and relationships will be designed once the
open questions in `PRODUCT_REQUIREMENTS.md` are answered.
