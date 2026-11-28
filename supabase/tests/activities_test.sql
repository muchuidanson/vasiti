-- Milestone 06 activity tests. Run with run_local.sh (needs the stubs and all
-- migrations applied). Any failed assertion raises and stops the run.
create schema act;
grant usage on schema act to anon, authenticated;

create function act.act_as(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', coalesce(uid::text, ''), false);
  if uid is null then execute 'set role anon'; else execute 'set role authenticated'; end if;
end;
$$;

create function act.expect_error(sql text, expected text) returns void language plpgsql as $$
begin
  execute sql;
  raise exception 'expected error "%" but succeeded: %', expected, sql;
exception when others then
  if sqlerrm not like '%' || expected || '%' then
    raise exception 'expected error "%" but got "%": %', expected, sqlerrm, sql;
  end if;
end;
$$;

create function act.check(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'FAILED: %', label; end if;
end;
$$;

create table act.ids (name text primary key, id uuid);
grant select, insert on act.ids to authenticated;
create function act.id(n text) returns uuid language sql stable as $$
  select id from act.ids where name = n
$$;
grant execute on all functions in schema act to anon, authenticated;

-- Fixtures: Dana hosts, Eli browses. Nairobi is around (-1.29, 36.82).
insert into auth.users (id, email) values
  ('d0000000-0000-0000-0000-00000000000d', 'dana@uni-a.ac.ke'),
  ('e0000000-0000-0000-0000-00000000000e', 'eli@gmail.com');
update public.profiles set display_name = 'Dana' where id = 'd0000000-0000-0000-0000-00000000000d';

-- Creation and validation ----------------------------------------------------------
select act.act_as('d0000000-0000-0000-0000-00000000000d');
insert into act.ids values ('near', public.create_activity(
  '  Study group  ', '  Bring notes ', 'study', ' Main library ',
  -1.2800, 36.8200, now() + interval '1 hour', now() + interval '3 hours'));
insert into act.ids values ('far', public.create_activity(
  'Football match', null, 'sports', null,
  -1.3500, 36.9000, now() + interval '2 hours'));
insert into act.ids values ('live', public.create_activity(
  'Coffee meetup', '', null, '',
  -1.2900, 36.8210, now() - interval '30 minutes', now() + interval '1 hour'));

select act.check(
  (select (title, description, place_name, category, host_id)
     = ('Study group', 'Bring notes', 'Main library', 'study', 'd0000000-0000-0000-0000-00000000000d'::uuid)
   from public.activities where id = act.id('near')),
  'create trims fields and sets host to the caller');
select act.check(
  (select (description, place_name, category) is not distinct from (null::text, null::text, 'other')
   from public.activities where id = act.id('live')),
  'blank optional fields become null and category defaults to other');
select act.check(
  (select ends_at - starts_at = interval '3 hours' from public.activities where id = act.id('far')),
  'missing end time defaults to three hours');

select act.expect_error($$select public.create_activity('ab', null, null, null, 0, 0, now() + interval '1 hour')$$, 'invalid_title');
select act.expect_error($$select public.create_activity(repeat('x', 81), null, null, null, 0, 0, now() + interval '1 hour')$$, 'invalid_title');
select act.expect_error($$select public.create_activity('Valid', repeat('x', 1001), null, null, 0, 0, now() + interval '1 hour')$$, 'description_too_long');
select act.expect_error($$select public.create_activity('Valid', null, 'party', null, 0, 0, now() + interval '1 hour')$$, 'invalid_category');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 91, 0, now() + interval '1 hour')$$, 'invalid_coordinates');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, -181, now() + interval '1 hour')$$, 'invalid_coordinates');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 'NaN', 0, now() + interval '1 hour')$$, 'invalid_coordinates');
select act.expect_error($$select public.create_activity('Valid', null, null, null, null, 0, now() + interval '1 hour')$$, 'invalid_coordinates');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, 0, now() - interval '2 hours')$$, 'invalid_start_time');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, 0, now() + interval '400 days')$$, 'invalid_start_time');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, 0, now() + interval '2 hours', now() + interval '1 hour')$$, 'invalid_end_time');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, 0, now() + interval '1 hour', now() + interval '9 days')$$, 'invalid_end_time');
select act.expect_error($$select public.create_activity('Valid', null, null, null, 0, 0, now() - interval '50 minutes', now() - interval '10 minutes')$$, 'invalid_end_time');

-- Clients cannot write the table directly or spoof the host.
select act.expect_error($$insert into public.activities (host_id, title, latitude, longitude, starts_at, ends_at)
  values ('e0000000-0000-0000-0000-00000000000e', 'Spoof', 0, 0, now() + interval '1 hour', now() + interval '2 hours')$$, 'permission denied');
select act.expect_error($$update public.activities set title = 'Hacked'$$, 'permission denied');
select act.expect_error($$delete from public.activities$$, 'permission denied');
reset role;

-- Database constraints hold even for privileged writes.
select act.expect_error($$insert into public.activities (host_id, title, latitude, longitude, starts_at, ends_at)
  values ('d0000000-0000-0000-0000-00000000000d', 'Bad', 95, 0, now(), now() + interval '1 hour')$$, 'activities_latitude_check');
select act.expect_error($$insert into public.activities (host_id, title, latitude, longitude, starts_at, ends_at)
  values ('d0000000-0000-0000-0000-00000000000d', 'Bad', 0, 0, now(), now() - interval '1 hour')$$, 'activities_time_range');

-- An already-ended and a cancelled activity for lifecycle checks.
insert into public.activities (host_id, title, latitude, longitude, starts_at, ends_at)
values ('d0000000-0000-0000-0000-00000000000d', 'Old picnic', -1.2850, 36.8150,
        now() - interval '5 hours', now() - interval '2 hours');
insert into act.ids select 'ended', id from public.activities where title = 'Old picnic';

-- Discovery ------------------------------------------------------------------------
select act.act_as('e0000000-0000-0000-0000-00000000000e');
select act.check(
  (select array_agg(title order by distance_m) = array['Coffee meetup', 'Study group', 'Football match']
   from public.get_activities_in_bounds(-1.5, 36.6, -1.1, 37.1, -1.2900, 36.8200)),
  'bounds query returns upcoming and live activities nearest first, not ended ones');
select act.check(
  (select array_agg(title order by starts_at) = array['Coffee meetup', 'Study group', 'Football match']
   from public.get_activities_in_bounds(-1.5, 36.6, -1.1, 37.1)),
  'bounds query without a centre returns null distances');
select act.check(
  (select count(*) = 0 from public.get_activities_in_bounds(10, 10, 11, 11)),
  'activities outside the box are excluded');
select act.check(
  (select count(*) = 1 from public.get_activities_in_bounds(-1.285, 36.81, -1.275, 36.83)),
  'a small box returns only what is inside it');
select act.check(
  (select (phase, host_display_name, is_mine) = ('live', 'Dana', false)
   from public.get_activities_in_bounds(-1.5, 36.6, -1.1, 37.1) where title = 'Coffee meetup'),
  'live phase, host display name and is_mine are returned');
select act.check(
  (select phase = 'upcoming' from public.get_activity(act.id('near'))),
  'future activity is upcoming');
select act.check(
  (select phase = 'ended' from public.get_activity(act.id('ended'))),
  'details still load for an ended activity');
select act.check(
  (select count(*) = 0 from public.activities),
  'non-hosts cannot read the table directly');
select act.check(
  (select count(*) = 1 from public.get_activities_in_bounds(-1.5, 36.6, -1.1, 37.1, null, null, 1)),
  'limit is applied');
reset role;

-- Antimeridian: a box from 179 to -179 longitude.
insert into public.activities (host_id, title, latitude, longitude, starts_at, ends_at)
values ('d0000000-0000-0000-0000-00000000000d', 'Fiji meetup', -17.0, 179.5, now(), now() + interval '2 hours');
select act.act_as('e0000000-0000-0000-0000-00000000000e');
select act.check(
  (select array_agg(title) = array['Fiji meetup'] from public.get_activities_in_bounds(-18, 179, -16, -179)),
  'boxes crossing the antimeridian work');

-- Ownership ------------------------------------------------------------------------
select act.expect_error(format($$select public.update_activity(%L, 'Taken over', null, null, null, 0, 0, now() + interval '1 hour')$$, act.id('near')), 'not_activity_host');
select act.expect_error(format($$select public.cancel_activity(%L)$$, act.id('near')), 'not_activity_host');
select act.expect_error($$select public.cancel_activity(gen_random_uuid())$$, 'activity_not_found');

select act.act_as('d0000000-0000-0000-0000-00000000000d');
select act.check((select count(*) = 5 from public.activities), 'hosts can read their own rows directly');
select public.update_activity(act.id('near'), 'Study group v2', 'Room 4', 'study', 'Library',
  -1.2810, 36.8190, (select starts_at from public.activities where id = act.id('near')));
select act.check(
  (select (title, description, latitude) = ('Study group v2', 'Room 4', -1.2810::double precision)
   from public.activities where id = act.id('near')),
  'host can edit their activity');
-- A live activity can be edited without moving its (past) start time.
select public.update_activity(act.id('live'), 'Coffee meetup!', null, null, null,
  -1.2900, 36.8210, (select starts_at from public.activities where id = act.id('live')),
  (select ends_at from public.activities where id = act.id('live')));
select act.expect_error(format($$select public.update_activity(%L, 'Moved', null, null, null, 0, 0, now() - interval '3 hours')$$, act.id('live')), 'invalid_start_time');
select act.expect_error(format($$select public.update_activity(%L, 'Again', null, null, null, 0, 0, now() + interval '1 hour')$$, act.id('ended')), 'activity_ended');
select act.expect_error(format($$select public.cancel_activity(%L)$$, act.id('ended')), 'activity_ended');

select public.cancel_activity(act.id('far'));
select public.cancel_activity(act.id('far'));
select act.check(
  (select phase = 'cancelled' from public.get_activity(act.id('far'))),
  'cancelled activity reports the cancelled phase (and cancelling twice is fine)');
select act.check(
  (select count(*) = 0 from public.get_activities_in_bounds(-1.5, 36.6, -1.1, 37.1) where id = act.id('far')),
  'cancelled activities leave the map');
select act.expect_error(format($$select public.update_activity(%L, 'Back on', null, null, null, 0, 0, now() + interval '1 hour')$$, act.id('far')), 'activity_cancelled');
select act.check(
  (select is_mine from public.get_activity(act.id('near'))),
  'is_mine is true for the host');
reset role;

-- Privacy: no host id or email in any read function.
select act.check(
  (select count(*) = 0 from information_schema.routines r
   join information_schema.parameters p on p.specific_name = r.specific_name
   where r.routine_schema = 'public'
     and r.routine_name in ('get_activities_in_bounds', 'get_activity')
     and p.parameter_mode = 'OUT'
     and p.parameter_name in ('host_id', 'email', 'user_id')),
  'read functions never return host ids or emails');

-- Live updates ---------------------------------------------------------------------
select act.check(
  (select count(*) >= 7 and bool_and(topic = 'activities' and private and event = 'activity_changed')
   from realtime.messages),
  'inserts and updates broadcast on the private activities topic');
select act.check(
  (select payload ? 'id' and payload ? 'op' and not payload ? 'host_id' and not payload ? 'title'
   from realtime.messages order by id desc limit 1),
  'broadcast payload carries only id and op');

select act.act_as('e0000000-0000-0000-0000-00000000000e');
select set_config('realtime.topic', 'activities', false);
select act.check((select count(*) > 0 from realtime.messages), 'signed-in users can receive activity broadcasts');
select set_config('realtime.topic', 'something-else', false);
select act.check((select count(*) = 0 from realtime.messages), 'other topics are not opened up');
select set_config('realtime.topic', 'activities', false);
reset role;

-- Signed-out users get nothing.
select act.act_as(null);
select act.expect_error($$select * from public.get_activities_in_bounds(-90, -180, 90, 180)$$, 'permission denied');
select act.expect_error($$select * from public.get_activity(gen_random_uuid())$$, 'permission denied');
select act.expect_error($$select public.create_activity('Anon', null, null, null, 0, 0, now() + interval '1 hour')$$, 'permission denied');
select act.expect_error($$select public.cancel_activity(gen_random_uuid())$$, 'permission denied');
select act.expect_error($$select * from public.activities$$, 'permission denied');
select act.check((select count(*) = 0 from realtime.messages), 'anon cannot receive activity broadcasts');
reset role;

select 'activities_test: all assertions passed' as result \gset
\echo :result
