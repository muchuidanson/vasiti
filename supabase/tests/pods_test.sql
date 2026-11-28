-- Milestone 07 Pods tests. Run with run_local.sh (needs the stubs and all
-- migrations applied, and the dblink extension for the concurrency check).
-- Any failed assertion raises and stops the run.
create schema podt;
grant usage on schema podt to anon, authenticated;

create function podt.act_as(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', coalesce(uid::text, ''), false);
  if uid is null then execute 'set role anon'; else execute 'set role authenticated'; end if;
end;
$$;

create function podt.expect_error(sql text, expected text) returns void language plpgsql as $$
begin
  execute sql;
  raise exception 'expected error "%" but succeeded: %', expected, sql;
exception when others then
  if sqlerrm not like '%' || expected || '%' then
    raise exception 'expected error "%" but got "%": %', expected, sqlerrm, sql;
  end if;
end;
$$;

create function podt.check(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'FAILED: %', label; end if;
end;
$$;

create table podt.ids (name text primary key, id uuid);
grant select, insert, update on podt.ids to authenticated;
create function podt.id(n text) returns uuid language sql stable as $$
  select id from podt.ids where name = n
$$;

-- Runs join_pod and reports 'ok' or the error message (for concurrent sessions).
create function podt.try_join(p uuid) returns text language plpgsql as $$
begin
  perform public.join_pod(p);
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;
grant execute on all functions in schema podt to anon, authenticated;

-- Fixtures: Olivia owns, Adam becomes admin, Mia and Ivy are members, Nora is an
-- outsider, Uma never confirmed her email.
insert into auth.users (id, email, email_confirmed_at) values
  ('00000000-0000-0000-0000-0000000000a1', 'olivia@uni-a.ac.ke', now()),
  ('00000000-0000-0000-0000-0000000000a2', 'adam@uni-b.ac.ke', now()),
  ('00000000-0000-0000-0000-0000000000a3', 'mia@gmail.com', now()),
  ('00000000-0000-0000-0000-0000000000a4', 'nora@gmail.com', now()),
  ('00000000-0000-0000-0000-0000000000a5', 'Ivy.Student@Uni-A.ac.ke', now()),
  ('00000000-0000-0000-0000-0000000000a6', 'uma@gmail.com', null);
update public.profiles set display_name = split_part(
  (select initcap(split_part(email, '@', 1)) from auth.users u where u.id = profiles.id), '.', 1);

-- Creation and validation ----------------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
insert into podt.ids values ('public', public.create_pod('  Chess Club ', ' Weekly games ', 'public'));
insert into podt.ids values ('private', public.create_pod('Study Circle', '', 'private'));
select podt.check(
  (select (name, description, visibility, member_count, my_role)
     = ('Chess Club', 'Weekly games', 'public', 1, 'owner')
   from public.get_pod(podt.id('public'))),
  'create trims fields and makes the creator the owner');
select podt.check(
  (select description is null from public.get_pod(podt.id('private'))),
  'blank description becomes null');
select podt.expect_error($$select public.create_pod('ab', null, 'public')$$, 'invalid_pod_name');
select podt.expect_error($$select public.create_pod(repeat('x', 61), null, 'public')$$, 'invalid_pod_name');
select podt.expect_error($$select public.create_pod('Valid', repeat('x', 501), 'public')$$, 'pod_description_too_long');
select podt.expect_error($$select public.create_pod('Valid', null, 'secret')$$, 'invalid_visibility');
select podt.expect_error($$select public.create_pod('Valid', null, null)$$, 'invalid_visibility');

-- Clients cannot write the tables directly.
select podt.expect_error($$insert into public.pods (name, visibility) values ('Spoof', 'public')$$, 'permission denied');
select podt.expect_error($$insert into public.pod_members (pod_id, user_id, role)
  values (podt.id('private'), '00000000-0000-0000-0000-0000000000a4', 'owner')$$, 'permission denied');
select podt.expect_error($$update public.pod_members set role = 'owner'$$, 'permission denied');
select podt.expect_error($$insert into public.pod_messages (pod_id, author_id, body)
  values (podt.id('private'), '00000000-0000-0000-0000-0000000000a1', 'hi')$$, 'permission denied');
select podt.expect_error($$insert into public.pod_invites (pod_id, invitee_id)
  values (podt.id('private'), '00000000-0000-0000-0000-0000000000a4')$$, 'permission denied');
select podt.expect_error($$delete from public.pods$$, 'permission denied');
reset role;

-- Database rules hold even for privileged writes.
select podt.expect_error($$insert into public.pod_members (pod_id, user_id, role)
  values (podt.id('public'), '00000000-0000-0000-0000-0000000000a4', 'owner')$$, 'pod_members_one_owner_idx');
select podt.expect_error($$update public.pod_members set removed_at = now() where role = 'owner'$$, 'pod_members_owner_not_removed');

-- Anonymous callers get nothing.
select podt.act_as(null);
select podt.expect_error($$select * from public.get_my_pods()$$, 'permission denied');
select podt.expect_error($$select public.join_pod(podt.id('public'))$$, 'permission denied');
select podt.expect_error($$select * from public.pods$$, 'permission denied');
reset role;

-- Public pods ----------------------------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select podt.check(
  (select array_agg(name) = array['Chess Club'] from public.discover_pods()),
  'discover lists public pods only');
select podt.check(
  (select my_role is null from public.discover_pods() where id = podt.id('public')),
  'discover shows non-members with no role');
select podt.expect_error($$select * from public.get_pod_messages(podt.id('public'))$$, 'not_pod_member');
select podt.expect_error($$select * from public.get_pod_members(podt.id('public'))$$, 'not_pod_member');
select podt.expect_error($$select * from public.send_pod_message(podt.id('public'), 'hi')$$, 'not_pod_member');
select public.join_pod(podt.id('public'));
select public.join_pod(podt.id('public'));
select podt.check(
  (select (member_count, my_role) = (2, 'member') from public.get_pod(podt.id('public'))),
  'joining a public pod is idempotent');
select podt.check(
  (select count(*) = 1 from public.get_my_pods()),
  'get_my_pods lists joined pods');
reset role;

-- Private pods are invisible to outsiders -----------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.check((select count(*) = 0 from public.get_pod(podt.id('private'))), 'outsider cannot see a private pod');
select podt.check((select count(*) = 0 from public.pods), 'outsider cannot read pods directly');
select podt.expect_error($$select public.join_pod(podt.id('private'))$$, 'pod_not_found');
select podt.expect_error($$select public.join_pod(gen_random_uuid())$$, 'pod_not_found');
select podt.expect_error($$select * from public.get_pod_messages(podt.id('private'))$$, 'not_pod_member');
select podt.expect_error($$select * from public.get_pod_members(podt.id('private'))$$, 'not_pod_member');
select podt.expect_error($$select * from public.send_pod_message(podt.id('private'), 'hi')$$, 'not_pod_member');
select podt.expect_error($$select public.update_pod(podt.id('private'), 'Mine now', null)$$, 'not_pod_member');
select podt.expect_error($$select public.invite_to_pod(podt.id('private'), 'nora@gmail.com')$$, 'not_pod_member');
reset role;

-- Invites --------------------------------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select public.invite_to_pod(podt.id('private'), '  ivy.student@UNI-A.AC.KE ');
select public.invite_to_pod(podt.id('private'), 'ivy.student@uni-a.ac.ke');
select public.invite_to_pod(podt.id('private'), 'adam@uni-b.ac.ke');
select public.invite_to_pod(podt.id('private'), 'mia@gmail.com');
-- Unknown, unconfirmed, self: same silent result.
select public.invite_to_pod(podt.id('private'), 'nobody@nowhere.com');
select public.invite_to_pod(podt.id('private'), 'uma@gmail.com');
select public.invite_to_pod(podt.id('private'), 'olivia@uni-a.ac.ke');
select podt.expect_error($$select public.invite_to_pod(podt.id('private'), 'not-an-email')$$, 'invalid_email');
select podt.expect_error($$select public.invite_to_pod(podt.id('private'), null)$$, 'invalid_email');
reset role;
select podt.check(
  (select array_agg(u.email order by u.email) = array['Ivy.Student@Uni-A.ac.ke', 'adam@uni-b.ac.ke', 'mia@gmail.com']
   from public.pod_invites i join auth.users u on u.id = i.invitee_id
   where i.pod_id = podt.id('private') and i.status = 'pending'),
  'invites match exact emails case-insensitively; unknown, unconfirmed, self and duplicates add nothing');

-- The invitee sees the pod and the invite, never emails or user ids.
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.check(
  (select (pod_name, invited_by_display_name, member_count) = ('Study Circle', 'Olivia', 1)
   from public.get_my_pod_invites()),
  'invitee sees pending invite with inviter name');
select podt.check(
  (select (has_pending_invite, my_role) is not distinct from (true, null::text) from public.get_pod(podt.id('private'))),
  'invitee can see the private pod before accepting');
select podt.expect_error($$select * from public.get_pod_messages(podt.id('private'))$$, 'not_pod_member');
select podt.expect_error($$select invited_by from public.pod_invites$$, 'permission denied');
insert into podt.ids select 'ivy_invite', invite_id from public.get_my_pod_invites();
reset role;

-- Someone else cannot answer Ivy's invite.
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.expect_error($$select public.respond_to_pod_invite(podt.id('ivy_invite'), true)$$, 'invite_not_found');
reset role;

select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select public.respond_to_pod_invite(podt.id('ivy_invite'), true);
select podt.check(
  (select my_role = 'member' from public.get_pod(podt.id('private'))),
  'accepting an invite makes the invitee a member');
select podt.expect_error($$select public.respond_to_pod_invite(podt.id('ivy_invite'), true)$$, 'invite_not_found');
reset role;

-- Mia declines; Adam accepts.
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select public.respond_to_pod_invite((select invite_id from public.get_my_pod_invites()), false);
select podt.check((select count(*) = 0 from public.get_pod(podt.id('private'))), 'declining leaves the pod invisible');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a2');
select public.respond_to_pod_invite((select invite_id from public.get_my_pod_invites()), true);
reset role;

-- Members cannot invite; owners and admins can revoke by email (silent result).
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.expect_error($$select public.invite_to_pod(podt.id('private'), 'mia@gmail.com')$$, 'not_pod_admin');
select podt.expect_error($$select public.revoke_pod_invite(podt.id('private'), 'mia@gmail.com')$$, 'not_pod_admin');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select public.invite_to_pod(podt.id('private'), 'mia@gmail.com');
select public.revoke_pod_invite(podt.id('private'), 'MIA@gmail.com');
select public.revoke_pod_invite(podt.id('private'), 'nobody@nowhere.com');
reset role;
select podt.check(
  (select count(*) = 0 from public.pod_invites i where i.pod_id = podt.id('private') and i.status = 'pending'),
  'revoke cancels the pending invite');
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select podt.check((select count(*) = 0 from public.get_my_pod_invites()), 'revoked invite disappears for the invitee');
reset role;

-- Roles ----------------------------------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select podt.check(
  (select array_agg((display_name, role, is_me)::text order by display_name)
     = array['(Adam,member,f)', '(Ivy,member,f)', '(Olivia,owner,t)']
   from public.get_pod_members(podt.id('private'))),
  'members list shows names, roles and is_me');
insert into podt.ids select 'adam_m', member_id from public.get_pod_members(podt.id('private')) where display_name = 'Adam';
insert into podt.ids select 'ivy_m', member_id from public.get_pod_members(podt.id('private')) where display_name = 'Ivy';
insert into podt.ids select 'olivia_m', member_id from public.get_pod_members(podt.id('private')) where is_me;
select public.set_pod_member_role(podt.id('adam_m'), 'admin');
select podt.expect_error($$select public.set_pod_member_role(podt.id('adam_m'), 'owner')$$, 'invalid_role');
select podt.expect_error($$select public.set_pod_member_role(podt.id('olivia_m'), 'member')$$, 'not_allowed');
select podt.expect_error($$select public.remove_pod_member(podt.id('olivia_m'))$$, 'not_allowed');
select podt.expect_error($$select public.leave_pod(podt.id('private'))$$, 'owner_cannot_leave');
reset role;

select podt.act_as('00000000-0000-0000-0000-0000000000a2');
select podt.check((select my_role = 'admin' from public.get_pod(podt.id('private'))), 'owner promoted Adam to admin');
select podt.expect_error($$select public.set_pod_member_role(podt.id('ivy_m'), 'admin')$$, 'not_allowed');
select podt.expect_error($$select public.remove_pod_member(podt.id('olivia_m'))$$, 'not_allowed');
select public.update_pod(podt.id('private'), ' Study Circle 2 ', ' Exams ');
reset role;

select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.expect_error($$select public.remove_pod_member(podt.id('adam_m'))$$, 'not_allowed');
select podt.expect_error($$select public.set_pod_member_role(podt.id('adam_m'), 'member')$$, 'not_allowed');
select podt.expect_error($$select public.update_pod(podt.id('private'), 'Taken over', null)$$, 'not_pod_admin');
select podt.check(
  (select (name, description) = ('Study Circle 2', 'Exams') from public.get_pod(podt.id('private'))),
  'admin edits are trimmed and saved');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.expect_error($$select public.remove_pod_member(podt.id('ivy_m'))$$, 'member_not_found');
select podt.expect_error($$select public.set_pod_member_role(podt.id('ivy_m'), 'admin')$$, 'member_not_found');
reset role;

-- Messages -------------------------------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
insert into podt.ids select 'm1', id from public.send_pod_message(podt.id('private'), '  Hello all  ');
select pg_sleep(0.01);
insert into podt.ids select 'm2', id from public.send_pod_message(podt.id('private'), 'Second');
select podt.expect_error($$select * from public.send_pod_message(podt.id('private'), '   ')$$, 'invalid_message');
select podt.expect_error($$select * from public.send_pod_message(podt.id('private'), repeat('x', 2001))$$, 'invalid_message');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select pg_sleep(0.01);
insert into podt.ids select 'm3', id from public.send_pod_message(podt.id('private'), 'Third');
select podt.check(
  (select array_agg(body) = array['Third', 'Second', 'Hello all'] from public.get_pod_messages(podt.id('private'))),
  'messages come newest first and trimmed');
select podt.check(
  (select (author_display_name, is_mine, is_deleted) = ('Ivy', false, false)
   from public.get_pod_messages(podt.id('private')) where id = podt.id('m1')),
  'message shows author name and is_mine');
select podt.check(
  (select array_agg(body) = array['Hello all']
   from public.get_pod_messages(podt.id('private'),
     (select created_at from public.get_pod_messages(podt.id('private'), p_message_id => podt.id('m2'))),
     podt.id('m2'))),
  'keyset paging returns older messages');
select podt.check(
  (select count(*) = 2 from public.get_pod_messages(podt.id('private'), p_limit => 2)),
  'limit is applied');
select podt.check(
  (select array_agg(body) = array['Third'] from public.pod_messages),
  'direct reads return only the caller''s own messages');
reset role;

-- Delete: authors their own, owner/admin anyone's, members nobody else's.
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.expect_error($$select public.delete_pod_message(podt.id('m3'))$$, 'not_allowed');
select public.delete_pod_message(podt.id('m1'));
select public.delete_pod_message(podt.id('m1'));
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a2');
select public.delete_pod_message(podt.id('m2'));
select podt.check(
  (select (body, author_display_name, is_deleted) is not distinct from (null::text, null::text, true)
   from public.get_pod_messages(podt.id('private')) where id = podt.id('m1')),
  'deleted messages keep their place with no text or author');
select podt.check(
  (select count(*) = 2 from public.get_pod_messages(podt.id('private')) where is_deleted),
  'admin can delete another member''s message');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.expect_error($$select public.delete_pod_message(podt.id('m3'))$$, 'message_not_found');
reset role;

-- Realtime -------------------------------------------------------------------------
select podt.check(
  (select bool_and(payload ?& array['id', 'op'] and not payload ? 'body' and private)
   from realtime.messages where topic = 'pod:' || podt.id('private') and event = 'message_changed'),
  'message broadcasts carry only id and op, on a private topic');
select podt.check(
  (select count(*) > 0 from realtime.messages where topic = 'pod:' || podt.id('private') and event = 'members_changed'),
  'membership changes are broadcast');

create function podt.can_receive(uid uuid, p_topic text) returns boolean language plpgsql as $$
declare n int;
begin
  perform podt.act_as(uid);
  perform set_config('realtime.topic', p_topic, false);
  select count(*) into n from realtime.messages m where m.topic = p_topic;
  reset role;
  return n > 0;
end;
$$;
select podt.check(podt.can_receive('00000000-0000-0000-0000-0000000000a5', 'pod:' || podt.id('private')), 'members receive pod broadcasts');
select podt.check(not podt.can_receive('00000000-0000-0000-0000-0000000000a4', 'pod:' || podt.id('private')), 'outsiders cannot receive pod broadcasts');
select podt.check(not podt.can_receive('00000000-0000-0000-0000-0000000000a3', 'pod:' || podt.id('private')), 'public pod members cannot receive another pod''s broadcasts');
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.check(not public.can_receive_pod_topic('pod:not-a-uuid'), 'malformed topics are rejected');
select podt.check(not public.can_receive_pod_topic('activities'), 'other topics are not granted by the pod policy');
reset role;

-- Removal ends access immediately ---------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a2');
select public.remove_pod_member(podt.id('ivy_m'));
select podt.expect_error($$select public.remove_pod_member(podt.id('ivy_m'))$$, 'member_not_found');
reset role;
select podt.check(not podt.can_receive('00000000-0000-0000-0000-0000000000a5', 'pod:' || podt.id('private')), 'removed member loses the Realtime channel');
select podt.act_as('00000000-0000-0000-0000-0000000000a5');
select podt.expect_error($$select * from public.get_pod_messages(podt.id('private'))$$, 'not_pod_member');
select podt.expect_error($$select * from public.send_pod_message(podt.id('private'), 'still here?')$$, 'not_pod_member');
select podt.expect_error($$select public.delete_pod_message(podt.id('m3'))$$, 'message_not_found');
select podt.check((select count(*) = 0 from public.pod_messages), 'removed member cannot read even own messages directly');
select podt.check((select count(*) = 0 from public.get_pod(podt.id('private'))), 'removed member cannot see the private pod');
select podt.check((select count(*) = 0 from public.get_my_pods() where id = podt.id('private')), 'removed pod leaves get_my_pods');
reset role;

-- Removed from a public pod: cannot rejoin alone, can come back by invite.
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select public.remove_pod_member((select member_id from public.get_pod_members(podt.id('public')) where display_name = 'Mia'));
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select podt.expect_error($$select public.join_pod(podt.id('public'))$$, 'removed_from_pod');
select podt.check((select is_removed from public.get_pod(podt.id('public'))), 'get_pod reports removal');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select public.invite_to_pod(podt.id('public'), 'mia@gmail.com');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select public.respond_to_pod_invite((select invite_id from public.get_my_pod_invites()), true);
select podt.check((select (my_role, is_removed) = ('member', false) from public.get_pod(podt.id('public'))), 're-invited member is restored');
-- Leaving is different from removal: a leaver may join a public pod again.
select public.leave_pod(podt.id('public'));
select podt.check((select my_role is null from public.get_pod(podt.id('public'))), 'leaving ends membership');
select public.join_pod(podt.id('public'));
select podt.check((select my_role = 'member' from public.get_pod(podt.id('public'))), 'a leaver can rejoin a public pod');
reset role;

-- Discovery search and paging ----------------------------------------------------
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
insert into podt.ids values ('pct', public.create_pod('100% Fun', null, 'public'));
select pg_sleep(0.01);
insert into podt.ids values ('chess2', public.create_pod('Chess Masters', null, 'public'));
select podt.check(
  (select array_agg(name order by name) = array['Chess Club', 'Chess Masters'] from public.discover_pods('  chess ')),
  'discover filters by name, case-insensitively');
select podt.check(
  (select array_agg(name) = array['100% Fun'] from public.discover_pods('%')),
  'search wildcards are matched literally');
select podt.check(
  (select array_agg(name) = array['Chess Masters'] from public.discover_pods(p_limit => 1)),
  'discover returns newest first');
select podt.check(
  (select array_agg(name) = array['100% Fun']
   from public.discover_pods(null,
     (select created_at from public.discover_pods(p_limit => 1)),
     (select id from public.discover_pods(p_limit => 1)), 1)),
  'discover keyset paging');
reset role;

-- No function returns emails or user ids --------------------------------------------
select podt.check(
  (select count(*) = 0 from pg_proc p, unnest(p.proargnames) a
   where p.pronamespace = 'public'::regnamespace
     and p.proname in ('get_pod', 'get_my_pods', 'discover_pods', 'get_pod_members',
       'get_my_pod_invites', 'get_pod_messages', 'send_pod_message')
     and (a ilike '%email%' or a in ('user_id', 'author_id', 'invitee_id', 'invited_by', 'host_id', 'deleted_by'))),
  'pod functions never return emails or user ids');
select podt.check(
  (select count(*) = 0 from information_schema.routine_privileges
   where routine_schema = 'public' and grantee in ('anon', 'PUBLIC')
     and routine_name in ('pod_user_for_email', 'pod_role', 'create_pod', 'get_pod_messages', 'invite_to_pod')),
  'anon and public cannot execute pod functions');
select podt.check(
  (select not has_function_privilege('authenticated', 'public.pod_user_for_email(text)', 'execute')),
  'clients cannot call the email lookup');

-- Size limit (500) ------------------------------------------------------------------
insert into auth.users (id, email, email_confirmed_at)
select ('10000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid, 'bulk' || g || '@example.com', now()
from generate_series(1, 1100) g;

-- Chess Club: owner + 498 bulk members = 499, plus Mia = 500 once she rejoins below.
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select public.leave_pod(podt.id('public'));
reset role;
insert into public.pod_members (pod_id, user_id)
select podt.id('public'), ('10000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid
from generate_series(1, 498) g;
select podt.act_as('00000000-0000-0000-0000-0000000000a3');
select public.join_pod(podt.id('public'));
select podt.check((select member_count = 500 from public.get_pod(podt.id('public'))), 'pod reaches 500 members');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.expect_error($$select public.join_pod(podt.id('public'))$$, 'pod_full');
reset role;
select podt.expect_error($$insert into public.pod_members (pod_id, user_id)
  values (podt.id('public'), '00000000-0000-0000-0000-0000000000a6')$$, 'pod_full');

-- A full pod: invites can be sent but accepting fails and the invite stays pending.
select podt.act_as('00000000-0000-0000-0000-0000000000a1');
select public.invite_to_pod(podt.id('public'), 'nora@gmail.com');
reset role;
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select podt.expect_error($$select public.respond_to_pod_invite((select invite_id from public.get_my_pod_invites()), true)$$, 'pod_full');
select podt.check((select count(*) = 1 from public.get_my_pod_invites()), 'invite stays pending when the pod is full');
reset role;
-- Removed rows do not count; restoring one counts again.
update public.pod_members set removed_at = now()
where pod_id = podt.id('public') and user_id = '10000000-0000-0000-0000-000000000001';
select podt.act_as('00000000-0000-0000-0000-0000000000a4');
select public.respond_to_pod_invite((select invite_id from public.get_my_pod_invites()), true);
reset role;
select podt.expect_error($$update public.pod_members set removed_at = null
  where pod_id = podt.id('public') and user_id = '10000000-0000-0000-0000-000000000001'$$, 'pod_full');

-- Concurrent joins (separate sessions via dblink) -----------------------------------
create extension if not exists dblink schema podt;
insert into podt.ids values ('race', (select id from public.pods where name = 'Chess Masters'));
-- Owner (Nora) + 496 = 497 members; 6 users race for the last 3 places.
insert into public.pod_members (pod_id, user_id)
select podt.id('race'), ('10000000-0000-0000-0000-' || lpad(g::text, 12, '0'))::uuid
from generate_series(501, 996) g;

create function podt.start_race() returns void language plpgsql as $$
declare
  conn text;
  i int;
begin
  for i in 1..6 loop
    conn := 'race' || i;
    -- The server connects to itself over the local socket; with peer auth that
    -- only works as the OS user running the server (usually postgres).
    begin
      perform podt.dblink_connect(conn, format('dbname=%s user=%s', current_database(), session_user));
    exception when others then
      perform podt.dblink_connect(conn, format('dbname=%s user=postgres', current_database()));
    end;
    perform podt.dblink_exec(conn, 'set role authenticated');
    perform podt.dblink_exec(conn, format(
      'set request.jwt.claim.sub = %L',
      '10000000-0000-0000-0000-' || lpad((996 + i)::text, 12, '0')));
    perform podt.dblink_send_query(conn, format('select podt.try_join(%L)', podt.id('race')));
  end loop;
end;
$$;

create table podt.race_results (result text);
create function podt.finish_race() returns void language plpgsql as $$
declare
  conn text;
  i int;
begin
  for i in 1..6 loop
    conn := 'race' || i;
    insert into podt.race_results select r from podt.dblink_get_result(conn) as t(r text);
    perform podt.dblink_disconnect(conn);
  end loop;
end;
$$;

-- Hold the pod row lock while all six sessions start, so they really contend.
begin;
select 1 from public.pods where id = podt.id('race') for update;
select podt.start_race();
select pg_sleep(0.5);
commit;
select podt.finish_race();

select podt.check(
  (select count(*) filter (where result = 'ok') = 3 and count(*) filter (where result = 'pod_full') = 3
   from podt.race_results),
  'concurrent joins: exactly 3 of 6 succeed, the rest get pod_full');
select podt.check(
  (select count(*) = 500 from public.pod_members where pod_id = podt.id('race') and removed_at is null),
  'concurrent joins never exceed 500 members');

-- Lock order: pod row -> membership rows -> invite rows ----------------------------
-- Helpers for the remaining concurrency tests.
create function podt.connect(conn text) returns void language plpgsql as $$
begin
  begin
    perform podt.dblink_connect(conn, format('dbname=%s user=%s', current_database(), session_user));
  exception when others then
    perform podt.dblink_connect(conn, format('dbname=%s user=postgres', current_database()));
  end;
end;
$$;

-- Opens a session acting as user number n (10000000-...-n) and returns its pid.
create function podt.open_as(conn text, n int) returns int language plpgsql as $$
declare
  pid int;
begin
  perform podt.connect(conn);
  perform podt.dblink_exec(conn, 'set role authenticated');
  perform podt.dblink_exec(conn, format('set request.jwt.claim.sub = %L', podt.bulk(n)));
  select t.p into pid from podt.dblink(conn, 'select pg_backend_pid()') as t(p int);
  return pid;
end;
$$;

create function podt.bulk(n int) returns uuid language sql immutable as $$
  select ('10000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid
$$;

-- Runs any statement and reports 'ok' or the error message.
create function podt.try(stmt text) returns text language plpgsql as $$
begin
  execute stmt;
  return 'ok';
exception when others then
  return sqlerrm;
end;
$$;

-- True when the row can be locked right now (nobody else holds it).
create function podt.row_free(tbl text, row_id uuid) returns boolean language plpgsql as $$
begin
  execute format('select 1 from public.%I where id = $1 for update nowait', tbl) using row_id;
  return true;
exception when lock_not_available then
  return false;
end;
$$;

create function podt.member_id(p uuid, n int) returns uuid language sql stable as $$
  select id from public.pod_members where pod_id = p and user_id = podt.bulk(n)
$$;
create function podt.invite_id(p uuid, n int) returns uuid language sql stable as $$
  select id from public.pod_invites where pod_id = p and invitee_id = podt.bulk(n) and status = 'pending'
$$;
grant execute on all functions in schema podt to anon, authenticated;

-- A holder session locks the pod row; the operation runs in a second session.
-- With the right order the operation waits on the pod before touching any
-- membership or invite row, so those rows are still free while it waits.
create function podt.check_lock_order(
  label text, p uuid, actor int, stmt text, member_row uuid, invite_row uuid
) returns void language plpgsql as $$
declare
  op_pid int;
  waiting boolean;
  free boolean := true;
  result text;
begin
  perform podt.connect('holder');
  perform podt.dblink_exec('holder', 'begin');
  perform 1 from podt.dblink('holder',
    format('select 1 from public.pods where id = %L for no key update', p)) as t(x int);
  op_pid := podt.open_as('op', actor);
  perform podt.dblink_send_query('op', format('select podt.try(%L)', stmt));
  perform pg_sleep(0.3);
  select wait_event_type = 'Lock' into waiting from pg_stat_activity where pid = op_pid;
  if member_row is not null then
    select t.f into free from podt.dblink('holder',
      format('select podt.row_free(%L, %L)', 'pod_members', member_row)) as t(f boolean);
  end if;
  if free and invite_row is not null then
    select t.f into free from podt.dblink('holder',
      format('select podt.row_free(%L, %L)', 'pod_invites', invite_row)) as t(f boolean);
  end if;
  perform podt.dblink_exec('holder', 'commit');
  select r into result from podt.dblink_get_result('op') as t(r text);
  perform podt.dblink_disconnect('op');
  perform podt.dblink_disconnect('holder');
  perform podt.check(waiting is true, label || ': waits on the pod row');
  perform podt.check(free, label || ': has not locked membership/invite rows before the pod');
  perform podt.check(result = 'ok', label || ': succeeds once the pod is free (got ' || result || ')');
end;
$$;

-- Fixture pod 'Locks', owned by user 1003; 1004-1007 are members, 1008-1011 invited.
select podt.act_as(podt.bulk(1003));
insert into podt.ids values ('locks', public.create_pod('Locks', null, 'public'));
reset role;
insert into public.pod_members (pod_id, user_id)
select podt.id('locks'), podt.bulk(g) from generate_series(1004, 1007) g;
insert into public.pod_invites (pod_id, invitee_id, invited_by)
select podt.id('locks'), podt.bulk(g), podt.bulk(1003) from generate_series(1008, 1011) g;

select podt.check_lock_order('remove_pod_member', podt.id('locks'), 1003,
  format('select public.remove_pod_member(%L)', podt.member_id(podt.id('locks'), 1004)),
  podt.member_id(podt.id('locks'), 1004), null);
select podt.check_lock_order('set_pod_member_role', podt.id('locks'), 1003,
  format('select public.set_pod_member_role(%L, %L)', podt.member_id(podt.id('locks'), 1005), 'admin'),
  podt.member_id(podt.id('locks'), 1005), null);
select podt.check_lock_order('leave_pod', podt.id('locks'), 1006,
  format('select public.leave_pod(%L)', podt.id('locks')),
  podt.member_id(podt.id('locks'), 1006), null);
select podt.check_lock_order('respond_to_pod_invite (accept)', podt.id('locks'), 1008,
  format('select public.respond_to_pod_invite(%L, true)', podt.invite_id(podt.id('locks'), 1008)),
  null, podt.invite_id(podt.id('locks'), 1008));
select podt.check_lock_order('respond_to_pod_invite (decline)', podt.id('locks'), 1009,
  format('select public.respond_to_pod_invite(%L, false)', podt.invite_id(podt.id('locks'), 1009)),
  null, podt.invite_id(podt.id('locks'), 1009));
select podt.check_lock_order('join_pod (with pending invite)', podt.id('locks'), 1010,
  format('select public.join_pod(%L)', podt.id('locks')),
  null, podt.invite_id(podt.id('locks'), 1010));
select podt.check_lock_order('revoke_pod_invite', podt.id('locks'), 1003,
  format('select public.revoke_pod_invite(%L, %L)', podt.id('locks'), 'bulk1011@example.com'),
  null, podt.invite_id(podt.id('locks'), 1011));
select podt.check_lock_order('invite_to_pod', podt.id('locks'), 1003,
  format('select public.invite_to_pod(%L, %L)', podt.id('locks'), 'bulk1012@example.com'),
  podt.member_id(podt.id('locks'), 1007), null);

select podt.check(
  (select removed_at is not null from public.pod_members where id = podt.member_id(podt.id('locks'), 1004))
  and (select role = 'admin' from public.pod_members where id = podt.member_id(podt.id('locks'), 1005))
  and podt.member_id(podt.id('locks'), 1006) is null
  and podt.member_id(podt.id('locks'), 1008) is not null
  and podt.member_id(podt.id('locks'), 1009) is null
  and podt.member_id(podt.id('locks'), 1010) is not null
  and podt.invite_id(podt.id('locks'), 1010) is null
  and podt.invite_id(podt.id('locks'), 1011) is null
  and podt.invite_id(podt.id('locks'), 1012) is not null,
  'lock-order operations all took effect');

-- Overlapping operations: runs each (actor, statement) in its own session at once.
create table podt.overlap_results (label text, result text);
create function podt.run_overlap(p uuid, ops text[][]) returns void language plpgsql as $$
declare
  i int;
begin
  truncate podt.overlap_results;
  perform podt.connect('holder');
  perform podt.dblink_exec('holder', 'begin');
  perform 1 from podt.dblink('holder',
    format('select 1 from public.pods where id = %L for no key update', p)) as t(x int);
  for i in 1..array_length(ops, 1) loop
    perform podt.open_as('ov' || i, ops[i][2]::int);
    perform podt.dblink_send_query('ov' || i, format('select podt.try(%L)', ops[i][3]));
  end loop;
  perform pg_sleep(0.3);
  perform podt.dblink_exec('holder', 'commit');
  perform podt.dblink_disconnect('holder');
  for i in 1..array_length(ops, 1) loop
    insert into podt.overlap_results
    select ops[i][1], r from podt.dblink_get_result('ov' || i) as t(r text);
    perform podt.dblink_disconnect('ov' || i);
  end loop;
end;
$$;

-- 1. Invite acceptances and joins race for the last 2 places (498 members).
select podt.act_as(podt.bulk(1020));
insert into podt.ids values ('crowd', public.create_pod('Crowd', null, 'public'));
reset role;
insert into public.pod_members (pod_id, user_id)
select podt.id('crowd'), podt.bulk(g) from generate_series(1, 497) g;
insert into public.pod_invites (pod_id, invitee_id, invited_by)
select podt.id('crowd'), podt.bulk(g), podt.bulk(1020) from generate_series(1021, 1023) g;
select podt.run_overlap(podt.id('crowd'), array[
  ['accept', '1021', format('select public.respond_to_pod_invite(%L, true)', podt.invite_id(podt.id('crowd'), 1021))],
  ['join', '1024', format('select public.join_pod(%L)', podt.id('crowd'))],
  ['accept', '1022', format('select public.respond_to_pod_invite(%L, true)', podt.invite_id(podt.id('crowd'), 1022))],
  ['join', '1025', format('select public.join_pod(%L)', podt.id('crowd'))],
  ['accept', '1023', format('select public.respond_to_pod_invite(%L, true)', podt.invite_id(podt.id('crowd'), 1023))],
  ['join', '1026', format('select public.join_pod(%L)', podt.id('crowd'))]
]);
select podt.check(
  (select count(*) filter (where result = 'ok') = 2 and count(*) filter (where result = 'pod_full') = 4
   from podt.overlap_results),
  'overlapping accepts and joins: exactly 2 succeed, the rest get pod_full, no deadlock');
select podt.check(public.pod_member_count(podt.id('crowd')) = 500,
  'overlapping accepts and joins stop at 500 members');
select podt.check(
  (select count(*) from public.pod_invites where pod_id = podt.id('crowd') and status = 'pending')
  = (select count(*) from podt.overlap_results where label = 'accept' and result = 'pod_full'),
  'invites rejected with pod_full stay pending; accepted ones do not');

-- 2. A full pod (500): removals, a leave, a role change, a revoke and a decline
--    overlap with an acceptance, a join and a second remove of the same member.
select podt.act_as(podt.bulk(1030));
insert into podt.ids values ('busy', public.create_pod('Busy', null, 'public'));
reset role;
insert into public.pod_members (pod_id, user_id, role) values (podt.id('busy'), podt.bulk(1031), 'admin');
insert into public.pod_members (pod_id, user_id)
select podt.id('busy'), podt.bulk(g) from generate_series(1032, 1035) g;
insert into public.pod_members (pod_id, user_id)
select podt.id('busy'), podt.bulk(g) from generate_series(501, 994) g;
insert into public.pod_invites (pod_id, invitee_id, invited_by)
select podt.id('busy'), podt.bulk(g), podt.bulk(1030) from generate_series(1036, 1038) g;
select podt.check(public.pod_member_count(podt.id('busy')) = 500, 'busy pod starts full');
select podt.run_overlap(podt.id('busy'), array[
  ['accept', '1036', format('select public.respond_to_pod_invite(%L, true)', podt.invite_id(podt.id('busy'), 1036))],
  ['remove', '1030', format('select public.remove_pod_member(%L)', podt.member_id(podt.id('busy'), 1032))],
  ['join', '1039', format('select public.join_pod(%L)', podt.id('busy'))],
  ['remove', '1031', format('select public.remove_pod_member(%L)', podt.member_id(podt.id('busy'), 1033))],
  ['remove-again', '1031', format('select public.remove_pod_member(%L)', podt.member_id(podt.id('busy'), 1032))],
  ['leave', '1034', format('select public.leave_pod(%L)', podt.id('busy'))],
  ['promote', '1030', format('select public.set_pod_member_role(%L, %L)', podt.member_id(podt.id('busy'), 1035), 'admin')],
  ['revoke', '1030', format('select public.revoke_pod_invite(%L, %L)', podt.id('busy'), 'bulk1037@example.com')],
  ['decline', '1038', format('select public.respond_to_pod_invite(%L, false)', podt.invite_id(podt.id('busy'), 1038))]
]);
select podt.check(
  not exists (select 1 from podt.overlap_results where result ilike '%deadlock%'),
  'overlapping membership operations never deadlock');
select podt.check(
  (select bool_and(result = 'ok') from podt.overlap_results
   where label in ('remove', 'leave', 'promote', 'revoke', 'decline')),
  'overlapping removals, leave, role change, revoke and decline all succeed');
select podt.check(
  (select result in ('ok', 'member_not_found') from podt.overlap_results where label = 'remove-again'),
  'a second removal of the same member is ok or member_not_found');
select podt.check(
  (select bool_and(result in ('ok', 'pod_full')) from podt.overlap_results where label in ('accept', 'join')),
  'overlapping accept and join succeed or get pod_full');
select podt.check(
  public.pod_member_count(podt.id('busy')) =
    497 + (select count(*) from podt.overlap_results where label in ('accept', 'join') and result = 'ok')
  and public.pod_member_count(podt.id('busy')) <= 500,
  'member count matches the operations and never exceeds 500');
select podt.check(
  (select count(*) = 2 from public.pod_members
   where pod_id = podt.id('busy') and removed_at is not null
     and user_id in (podt.bulk(1032), podt.bulk(1033)))
  and podt.member_id(podt.id('busy'), 1034) is null
  and (select role = 'admin' from public.pod_members where id = podt.member_id(podt.id('busy'), 1035))
  and podt.invite_id(podt.id('busy'), 1037) is null
  and podt.invite_id(podt.id('busy'), 1038) is null
  and (select count(*) = 1 from public.pod_members
       where pod_id = podt.id('busy') and role = 'owner' and user_id = podt.bulk(1030)),
  'overlapping operations leave consistent state and one owner');

select 'pods_test: all assertions passed' as result \gset
\echo :result
