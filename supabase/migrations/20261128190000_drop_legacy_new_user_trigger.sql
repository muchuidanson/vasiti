-- The project had a pre-existing trigger, on_auth_user_created -> public.handle_new_user(),
-- that inserts public.profiles(username, ...) columns which do not exist. It would make
-- every sign-up fail. Profiles are created by on_auth_user_synced instead.
drop trigger if exists on_auth_user_created on auth.users;
drop function if exists public.handle_new_user();

-- Signed-out (anon) clients have no policies on these tables; remove the grant too.
revoke select on public.profiles, public.institutions, public.institution_domains from anon;
