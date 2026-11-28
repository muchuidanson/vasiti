-- Milestone 05 engagement tests. Run with run_local.sh (needs the stubs and all
-- migrations applied). Any failed assertion raises and stops the run.
create schema tests;
grant usage on schema tests to anon, authenticated;

create function tests.act_as(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', coalesce(uid::text, ''), false);
  if uid is null then execute 'set role anon'; else execute 'set role authenticated'; end if;
end;
$$;

-- Runs sql and requires it to fail with a message containing expected.
create function tests.expect_error(sql text, expected text) returns void language plpgsql as $$
begin
  execute sql;
  raise exception 'expected error "%" but succeeded: %', expected, sql;
exception when others then
  if sqlerrm not like '%' || expected || '%' then
    raise exception 'expected error "%" but got "%": %', expected, sqlerrm, sql;
  end if;
end;
$$;

create function tests.check(ok boolean, label text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'FAILED: %', label; end if;
end;
$$;

grant execute on all functions in schema tests to anon, authenticated;

-- Fixtures: Alice posts publicly and anonymously; Bob and Cara engage.
insert into auth.users (id, email) values
  ('a0000000-0000-0000-0000-00000000000a', 'alice@uni-a.ac.ke'),
  ('b0000000-0000-0000-0000-00000000000b', 'bob@uni-b.ac.ke'),
  ('c0000000-0000-0000-0000-00000000000c', 'cara@gmail.com');
update public.profiles set display_name = 'Alice' where id = 'a0000000-0000-0000-0000-00000000000a';
update public.profiles set display_name = 'Bob' where id = 'b0000000-0000-0000-0000-00000000000b';

create table tests.ids (name text primary key, id uuid);
grant select, insert on tests.ids to authenticated;

select tests.act_as('a0000000-0000-0000-0000-00000000000a');
insert into tests.ids values ('public_post', public.create_post('Public post', false, '[]'));
insert into tests.ids values ('anon_post', public.create_post('Anonymous post', true, '[]'));
reset role;

create function tests.id(n text) returns uuid language sql stable as $$
  select id from tests.ids where name = n
$$;
grant execute on function tests.id(text) to authenticated, anon;

-- Voting ---------------------------------------------------------------------------
select tests.act_as('b0000000-0000-0000-0000-00000000000b');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (1, 0, 1, 1) from public.set_post_vote(tests.id('public_post'), 1)),
  'upvote is created');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (1, 0, 1, 1) from public.set_post_vote(tests.id('public_post'), 1)),
  'repeating a vote does not double count');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (0, 1, -1, -1) from public.set_post_vote(tests.id('public_post'), -1)),
  'switching to a downvote replaces the upvote');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (0, 0, 0, 0) from public.set_post_vote(tests.id('public_post'), 0)),
  'vote is removed');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (0, 1, -1, -1) from public.set_post_vote(tests.id('anon_post'), -1)),
  'downvote is created (anonymous post)');
select public.set_post_vote(tests.id('public_post'), 1);
select tests.expect_error($$select public.set_post_vote(tests.id('public_post'), 2)$$, 'invalid_vote');
select tests.expect_error($$select public.set_post_vote(gen_random_uuid(), 1)$$, 'post_not_found');

select tests.act_as('c0000000-0000-0000-0000-00000000000c');
select tests.check(
  (select (upvotes, downvotes, score, my_vote) = (1, 1, 0, -1) from public.set_post_vote(tests.id('public_post'), -1)),
  'a second user votes independently');
select tests.check((select count(*) = 1 from public.post_votes), 'users see only their own votes');
-- Direct writes are rejected for everyone.
select tests.expect_error($$insert into public.post_votes (post_id, user_id, value) values (tests.id('public_post'), 'b0000000-0000-0000-0000-00000000000b', 1)$$, 'permission denied');
select tests.expect_error($$update public.post_votes set value = 1$$, 'permission denied');
select tests.expect_error($$delete from public.post_votes$$, 'permission denied');
reset role;

select tests.check((select count(*) = 3 from public.post_votes), 'one row per user per post');
select tests.expect_error(
  $$insert into public.post_votes (post_id, user_id, value) values (tests.id('public_post'), 'b0000000-0000-0000-0000-00000000000b', 1)$$,
  'post_votes_one_per_user');
select tests.expect_error(
  $$insert into public.post_votes (post_id, user_id, value) values (tests.id('anon_post'), 'c0000000-0000-0000-0000-00000000000c', 5)$$,
  'check constraint');

-- Comments -------------------------------------------------------------------------
select tests.act_as('b0000000-0000-0000-0000-00000000000b');
insert into tests.ids select 'bob_comment', id from public.add_post_comment(tests.id('anon_post'), '  First!  ');
select tests.check(
  (select body = 'First!' and author_display_name = 'Bob' and is_mine
   from public.get_post_comments(tests.id('anon_post')) where id = tests.id('bob_comment')),
  'comment is created, trimmed and shows the author name');
select tests.expect_error($$select * from public.add_post_comment(tests.id('anon_post'), '   ')$$, 'comment_empty');
select tests.expect_error($$select * from public.add_post_comment(tests.id('anon_post'), repeat('x', 1001))$$, 'comment_too_long');
select tests.check(
  (select count(*) = 1 from public.add_post_comment(tests.id('anon_post'), repeat('x', 1000))),
  '1000 characters is allowed');
select tests.expect_error($$select * from public.add_post_comment(gen_random_uuid(), 'hi')$$, 'post_not_found');
select tests.expect_error($$insert into public.post_comments (post_id, author_id, body) values (tests.id('anon_post'), 'a0000000-0000-0000-0000-00000000000a', 'spoof')$$, 'permission denied');
select tests.expect_error($$update public.post_comments set body = 'edited'$$, 'permission denied');

-- Replies ----------------------------------------------------------------------------
select tests.act_as('a0000000-0000-0000-0000-00000000000a');
insert into tests.ids select 'alice_reply', id from public.add_post_comment(tests.id('anon_post'), 'Reply from the poster', tests.id('bob_comment'));
select tests.check(
  (select parent_comment_id = tests.id('bob_comment') from public.get_post_comments(tests.id('anon_post')) where id = tests.id('alice_reply')),
  'reply keeps its parent');
select tests.expect_error($$select * from public.add_post_comment(tests.id('anon_post'), 'nested', tests.id('alice_reply'))$$, 'reply_to_reply');
select tests.expect_error($$select * from public.add_post_comment(tests.id('public_post'), 'cross', tests.id('bob_comment'))$$, 'invalid_parent');
reset role;
-- Database-level guards, even for privileged writes.
select tests.expect_error(
  $$insert into public.post_comments (post_id, author_id, parent_comment_id, body) values (tests.id('anon_post'), 'c0000000-0000-0000-0000-00000000000c', tests.id('alice_reply'), 'deep')$$,
  'reply_to_reply');
select tests.expect_error(
  $$insert into public.post_comments (post_id, author_id, parent_comment_id, body) values (tests.id('public_post'), 'c0000000-0000-0000-0000-00000000000c', tests.id('bob_comment'), 'cross')$$,
  'post_comments_parent_same_post');
select tests.expect_error(
  $$update public.post_comments set parent_comment_id = tests.id('alice_reply') where id = tests.id('bob_comment')$$,
  'reply_to_reply');

-- Anonymity -------------------------------------------------------------------------
select tests.act_as('c0000000-0000-0000-0000-00000000000c');
select tests.check(
  (select author_display_name is null and not is_mine from public.get_feed() where id = tests.id('anon_post')),
  'anonymous post has no author name in the feed');
select tests.check(
  (select upvotes = 0 and downvotes = 1 and score = -1 and comment_count = 3 and my_vote = 0
   from public.get_feed() where id = tests.id('anon_post')),
  'feed returns engagement totals');
select tests.check(
  (select my_vote = -1 and score = 0 from public.get_feed() where id = tests.id('public_post')),
  'feed returns the caller''s vote');
select tests.check(
  not exists (
    select 1 from information_schema.routines r
    join information_schema.parameters p on p.specific_name = r.specific_name
    where r.routine_schema = 'public'
      and r.routine_name in ('get_feed', 'get_post_comments', 'add_post_comment', 'set_post_vote')
      and p.parameter_name in ('author_id', 'user_id', 'email')
  ),
  'no engagement function returns author ids or emails');
select tests.check((select count(*) = 0 from public.posts), 'other users cannot read posts directly');
select tests.check((select count(*) = 0 from public.post_comments), 'other users cannot read comments directly');

-- Deletion ---------------------------------------------------------------------------
select tests.expect_error($$select public.delete_post_comment(tests.id('bob_comment'))$$, 'not_comment_author');
select tests.act_as('b0000000-0000-0000-0000-00000000000b');
select public.delete_post_comment(tests.id('bob_comment'));
select tests.check(
  (select is_deleted and body is null and author_display_name is null
   from public.get_post_comments(tests.id('anon_post')) where id = tests.id('bob_comment')),
  'deleted parent with replies is shown as deleted');
select tests.check(
  (select count(*) = 1 from public.get_post_comments(tests.id('anon_post')) where parent_comment_id = tests.id('bob_comment')),
  'replies survive the parent''s deletion');
select tests.expect_error($$select public.delete_post_comment(tests.id('bob_comment'))$$, 'comment_not_found');
select tests.expect_error($$select * from public.add_post_comment(tests.id('anon_post'), 'late reply', tests.id('bob_comment'))$$, 'comment_not_found');
select tests.act_as('a0000000-0000-0000-0000-00000000000a');
select public.delete_post_comment(tests.id('alice_reply'));
select tests.check(
  not exists (select 1 from public.get_post_comments(tests.id('anon_post')) where id in (tests.id('bob_comment'), tests.id('alice_reply'))),
  'deleted comments without visible replies are hidden');
select tests.check(
  (select comment_count = 1 from public.get_feed() where id = tests.id('anon_post')),
  'comment count excludes deleted comments');

-- Pagination -------------------------------------------------------------------------
select tests.act_as('c0000000-0000-0000-0000-00000000000c');
select id from public.add_post_comment(tests.id('public_post'), 'c1');
select id from public.add_post_comment(tests.id('public_post'), 'c2');
select id from public.add_post_comment(tests.id('public_post'), 'c3');
select id from public.add_post_comment(tests.id('public_post'), 'c4');
select id from public.add_post_comment(tests.id('public_post'), 'c5');
select tests.check(
  (select array_agg(body order by created_at, id) = array['c1', 'c2'] from public.get_post_comments(tests.id('public_post'), null, null, 2)),
  'first comment page is oldest first');
select tests.check(
  (select array_agg(g.body order by g.created_at, g.id) = array['c3', 'c4']
   from (select created_at, id from public.get_post_comments(tests.id('public_post'), null, null, 2) order by created_at desc, id desc limit 1) last,
   lateral public.get_post_comments(tests.id('public_post'), last.created_at, last.id, 2) g),
  'next comment page continues after the cursor');

-- Signed-out access -------------------------------------------------------------------
select tests.act_as(null);
select tests.expect_error($$select * from public.get_feed()$$, 'permission denied');
select tests.expect_error($$select * from public.get_post_comments(tests.id('anon_post'))$$, 'permission denied');
select tests.expect_error($$select * from public.set_post_vote(tests.id('anon_post'), 1)$$, 'permission denied');
select tests.expect_error($$select * from public.add_post_comment(tests.id('anon_post'), 'hi')$$, 'permission denied');
select tests.expect_error($$select public.delete_post_comment(gen_random_uuid())$$, 'permission denied');
select tests.expect_error($$select * from public.post_votes$$, 'permission denied');
select tests.expect_error($$select * from public.post_comments$$, 'permission denied');
reset role;

\echo 'post_engagement_test: all assertions passed'
