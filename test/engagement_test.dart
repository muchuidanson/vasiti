import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';
import 'package:vasiti/features/posts/data/supabase_engagement_repository.dart';
import 'package:vasiti/features/posts/data/supabase_posts_repository.dart';
import 'package:vasiti/features/posts/domain/comment_rules.dart';
import 'package:vasiti/features/posts/domain/post.dart';
import 'package:vasiti/features/posts/domain/post_comment.dart';
import 'package:vasiti/features/posts/domain/post_failure.dart';
import 'package:vasiti/features/posts/presentation/comments_controller.dart';
import 'package:vasiti/features/posts/presentation/comments_screen.dart';
import 'package:vasiti/features/posts/presentation/feed_controller.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_engagement_repository.dart';
import 'support/fake_posts_repository.dart';

const _failure = PostFailure(PostFailureType.network);

Post _withVotes(Post p, int up, int down, [int mine = 0]) => p.copyWith(
  votes: VoteTally(upvotes: up, downvotes: down, myVote: mine),
);

ProviderContainer _container(
  FakePostsRepository posts,
  FakeEngagementRepository engagement,
) {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        FakeAuthRepository(initialUser: testUser),
      ),
      postsRepositoryProvider.overrideWithValue(posts),
      engagementRepositoryProvider.overrideWithValue(engagement),
    ],
  );
  addTearDown(c.dispose);
  c.listen(feedProvider, (_, _) {});
  return c;
}

Post _post(ProviderContainer c, String id) =>
    c.read(feedProvider).value!.posts.firstWhere((p) => p.id == id);

Future<void> _pumpApp(
  WidgetTester tester,
  FakePostsRepository posts,
  FakeEngagementRepository engagement,
) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(initialUser: testUser),
        ),
        postsRepositoryProvider.overrideWithValue(posts),
        engagementRepositoryProvider.overrideWithValue(engagement),
      ],
      child: const VasitiApp(),
    ),
  );
  await tester.pumpAndSettle();
}

String _score(WidgetTester tester, String postId) =>
    tester.widget<Text>(find.byKey(Key('score-$postId'))).data!;

void main() {
  group('vote rules', () {
    test('tapping the active vote removes it, otherwise replaces it', () {
      expect(Vote.next(Vote.none, Vote.up), Vote.up);
      expect(Vote.next(Vote.up, Vote.up), Vote.none);
      expect(Vote.next(Vote.up, Vote.down), Vote.down);
      expect(Vote.next(Vote.down, Vote.down), Vote.none);
    });

    test('tally moves the caller between up and down counts', () {
      const t = VoteTally(upvotes: 3, downvotes: 1, myVote: Vote.up);
      expect(t.score, 2);
      expect(
        t.withMyVote(Vote.down),
        const VoteTally(upvotes: 2, downvotes: 2, myVote: Vote.down),
      );
      expect(
        t.withMyVote(Vote.none),
        const VoteTally(upvotes: 2, downvotes: 1, myVote: Vote.none),
      );
      expect(
        VoteTally.none.withMyVote(Vote.up),
        const VoteTally(upvotes: 1, downvotes: 0, myVote: Vote.up),
      );
    });
  });

  group('comment rules', () {
    test('requires trimmed, non-empty text up to 1000 characters', () {
      expect(CommentRules.validate('   '), PostFailureType.commentEmpty);
      expect(CommentRules.validate('  hi  '), isNull);
      expect(CommentRules.validate('x' * 1000), isNull);
      expect(CommentRules.validate('x' * 1001), PostFailureType.commentTooLong);
      expect(CommentRules.validate(' ${'x' * 1000} '), isNull);
    });

    test('rows are grouped into threads in server order', () {
      PostComment c(String id, int minute, [String? parent]) => PostComment(
        id: id,
        postId: 'p',
        parentCommentId: parent,
        createdAt: DateTime.utc(2026, 1, 1, 0, minute),
        isMine: false,
        body: id,
      );
      final threads = groupIntoThreads([
        c('a', 1),
        c('b', 2),
        c('b1', 3, 'b'),
        c('a1', 4, 'a'),
        c('a2', 5, 'a'),
        c('orphan', 6, 'zzz'),
      ]);
      expect(threads.map((t) => t.comment.id), ['a', 'b']);
      expect(threads[0].replies.map((r) => r.id), ['a1', 'a2']);
      expect(threads[1].replies.map((r) => r.id), ['b1']);
    });
  });

  group('data mapping', () {
    test('feed rows carry engagement and still hide anonymous names', () {
      final post = postFromFeedRow({
        'id': 'p1',
        'body': 'hi',
        'is_anonymous': true,
        'created_at': '2026-11-28T10:00:00Z',
        'author_display_name': 'Leaked',
        'is_mine': false,
        'media': <dynamic>[],
        'upvotes': 5,
        'downvotes': 2,
        'score': 3,
        'my_vote': -1,
        'comment_count': 4,
      });
      expect(post.authorDisplayName, isNull);
      expect(post.votes, const VoteTally(upvotes: 5, downvotes: 2, myVote: -1));
      expect(post.votes.score, 3);
      expect(post.commentCount, 4);
    });

    test('M04-shaped feed rows default to no engagement', () {
      final post = postFromFeedRow({
        'id': 'p1',
        'body': 'hi',
        'is_anonymous': false,
        'created_at': '2026-11-28T10:00:00Z',
        'author_display_name': 'Alice',
        'is_mine': true,
        'media': <dynamic>[],
      });
      expect(post.votes, VoteTally.none);
      expect(post.commentCount, 0);
      expect(post.isMine, isTrue);
    });

    test('comment rows map, and deleted rows drop text and name', () {
      final comment = commentFromRow({
        'id': 'c1',
        'post_id': 'p1',
        'parent_comment_id': 'c0',
        'body': 'hello',
        'created_at': '2026-11-28T10:00:00Z',
        'author_display_name': 'Bob',
        'is_mine': true,
        'is_deleted': false,
      });
      expect(comment.isReply, isTrue);
      expect(comment.authorDisplayName, 'Bob');
      expect(comment.isMine, isTrue);

      final deleted = commentFromRow({
        'id': 'c2',
        'post_id': 'p1',
        'parent_comment_id': null,
        'body': 'stale',
        'created_at': '2026-11-28T10:00:00Z',
        'author_display_name': 'Bob',
        'is_mine': true,
        'is_deleted': true,
      });
      expect(deleted.body, isNull);
      expect(deleted.authorDisplayName, isNull);
      expect(deleted.isMine, isFalse);
    });

    test('maps engagement errors', () {
      PostFailureType map(String message, [String code = 'P0001']) =>
          mapPostgrestException(
            PostgrestException(message: message, code: code),
          ).type;
      expect(map('comment_empty'), PostFailureType.commentEmpty);
      expect(map('comment_too_long'), PostFailureType.commentTooLong);
      expect(map('post_not_found'), PostFailureType.postNotFound);
      expect(map('comment_not_found'), PostFailureType.commentNotFound);
      expect(map('reply_to_reply'), PostFailureType.invalidReply);
      expect(map('invalid_parent'), PostFailureType.invalidReply);
      expect(map('not_comment_author'), PostFailureType.notCommentAuthor);
      expect(map('invalid_vote'), PostFailureType.unknown);
    });
  });

  group('voting', () {
    late FakePostsRepository posts;
    late FakeEngagementRepository engagement;
    late ProviderContainer c;

    setUp(() async {
      posts = FakePostsRepository([
        _withVotes(fakePost(1), 2, 1),
        fakePost(2, anonymous: true, name: 'Secret'),
      ]);
      engagement = FakeEngagementRepository()
        ..votes['post-1'] = {'u-a': 1, 'u-b': 1, 'u-c': -1};
      c = _container(posts, engagement);
      await c.read(feedProvider.future);
    });

    test('upvote, switch to downvote, then remove', () async {
      final feed = c.read(feedProvider.notifier);
      await feed.vote('post-1', Vote.up);
      expect(_post(c, 'post-1').votes, engagement.tally('post-1'));
      expect(_post(c, 'post-1').votes.score, 2);
      expect(_post(c, 'post-1').votes.myVote, Vote.up);

      await feed.vote('post-1', Vote.down);
      expect(_post(c, 'post-1').votes.score, 0);
      expect(_post(c, 'post-1').votes.myVote, Vote.down);
      expect(engagement.votes['post-1']!['user-1'], Vote.down);

      await feed.vote('post-1', Vote.down);
      expect(_post(c, 'post-1').votes.score, 1);
      expect(_post(c, 'post-1').votes.myVote, Vote.none);
      expect(engagement.votes['post-1']!.containsKey('user-1'), isFalse);
      expect(engagement.voteCalls, [
        ('post-1', 1),
        ('post-1', -1),
        ('post-1', 0),
      ]);
    });

    test('shows the vote immediately and ignores repeat taps', () async {
      engagement.voteGate = Completer();
      final feed = c.read(feedProvider.notifier);
      final pending = feed.vote('post-2', Vote.down);
      expect(_post(c, 'post-2').votes.myVote, Vote.down);
      expect(_post(c, 'post-2').votes.score, -1);

      await feed.vote('post-2', Vote.down);
      await feed.vote('post-2', Vote.up);
      expect(engagement.voteCalls, [('post-2', -1)]);

      engagement.voteGate!.complete();
      await pending;
      expect(_post(c, 'post-2').votes.score, -1);
      expect(engagement.votes['post-2'], {'user-1': -1});
    });

    test('rolls back when saving fails', () async {
      engagement.voteFailure = _failure;
      final before = _post(c, 'post-1').votes;
      await expectLater(
        c.read(feedProvider.notifier).vote('post-1', Vote.up),
        throwsA(isA<PostFailure>()),
      );
      expect(_post(c, 'post-1').votes, before);
    });

    test('a deleted post is removed from the feed', () async {
      final gone = FakeEngagementRepository(postIds: {'post-1'});
      final c2 = _container(posts, gone);
      await c2.read(feedProvider.future);
      await expectLater(
        c2.read(feedProvider.notifier).vote('post-2', Vote.up),
        throwsA(
          isA<PostFailure>().having(
            (f) => f.type,
            'type',
            PostFailureType.postNotFound,
          ),
        ),
      );
      expect(c2.read(feedProvider).value!.posts.map((p) => p.id), ['post-1']);
    });

    test('users vote independently, one vote each', () async {
      await engagement.setVote('post-2', Vote.up);
      engagement.userId = 'user-2';
      await engagement.setVote('post-2', Vote.up);
      await engagement.setVote('post-2', Vote.up);
      expect(
        engagement.tally('post-2'),
        const VoteTally(upvotes: 2, downvotes: 0, myVote: Vote.up),
      );
      await engagement.setVote('post-2', Vote.none);
      engagement.userId = 'user-1';
      expect(
        engagement.tally('post-2'),
        const VoteTally(upvotes: 1, downvotes: 0, myVote: Vote.up),
      );
    });

    test('voting keeps anonymous posts anonymous', () async {
      await c.read(feedProvider.notifier).vote('post-2', Vote.up);
      final post = _post(c, 'post-2');
      expect(post.isAnonymous, isTrue);
      expect(post.authorDisplayName, 'Secret');
      expect(post.votes.score, 1);
      expect(post.isMine, isFalse);
    });
  });

  group('comments controller', () {
    late FakeEngagementRepository engagement;
    late ProviderContainer c;

    setUp(() async {
      engagement = FakeEngagementRepository();
      c = _container(
        FakePostsRepository([
          fakePost(1).copyWith(commentCount: 2),
          fakePost(2),
        ]),
        engagement,
      );
      await c.read(feedProvider.future);
    });

    Future<CommentsState> load(String postId) {
      c.listen(commentsProvider(postId), (_, _) {});
      return c.read(commentsProvider(postId).future);
    }

    CommentsController controller(String postId) =>
        c.read(commentsProvider(postId).notifier);

    test('loads oldest first with replies under their parent', () async {
      final first = engagement.seedComment('post-1', 'first');
      engagement
        ..seedComment('post-1', 'second')
        ..seedComment('post-1', 'reply', parentId: first)
        ..seedComment('post-2', 'elsewhere');
      final state = await load('post-1');
      expect(state.threads.map((t) => t.comment.body), ['first', 'second']);
      expect(state.threads.first.replies.single.body, 'reply');
      expect(state.threads.first.comment.authorDisplayName, 'Bob');
      expect(state.hasMore, isFalse);
    });

    test('pages through top-level comments', () async {
      for (var i = 0; i < 25; i++) {
        engagement.seedComment('post-1', 'c$i');
      }
      final state = await load('post-1');
      expect(state.threads, hasLength(20));
      expect(state.hasMore, isTrue);
      await controller('post-1').loadMore();
      final next = c.read(commentsProvider('post-1')).value!;
      expect(next.threads, hasLength(25));
      expect(next.threads.last.comment.body, 'c24');
      expect(next.hasMore, isFalse);
    });

    test('adds a trimmed comment and updates the feed count', () async {
      await load('post-1');
      expect(await controller('post-1').add('  Nice post  '), isTrue);
      final state = c.read(commentsProvider('post-1')).value!;
      expect(state.threads.single.comment.body, 'Nice post');
      expect(state.threads.single.comment.isMine, isTrue);
      expect(_post(c, 'post-1').commentCount, 3);
    });

    test('rejects empty and too-long comments without sending', () async {
      await load('post-1');
      for (final body in ['   ', 'x' * 1001]) {
        await expectLater(
          controller('post-1').add(body),
          throwsA(isA<PostFailure>()),
        );
      }
      expect(engagement.addCalls, 0);
    });

    test('ignores a second submit while one is sending', () async {
      await load('post-1');
      engagement.addGate = Completer();
      final first = controller('post-1').add('one');
      expect(await controller('post-1').add('two'), isFalse);
      engagement.addGate!.complete();
      expect(await first, isTrue);
      expect(engagement.addCalls, 1);
      expect(engagement.commentCount('post-1'), 1);
    });

    test('a failed send keeps state and can be retried', () async {
      await load('post-1');
      engagement.addFailure = _failure;
      await expectLater(
        controller('post-1').add('hello'),
        throwsA(isA<PostFailure>()),
      );
      expect(c.read(commentsProvider('post-1')).value!.threads, isEmpty);
      engagement.addFailure = null;
      expect(await controller('post-1').add('hello'), isTrue);
    });

    test('replies go under their parent', () async {
      engagement.seedComment('post-1', 'parent');
      final parent = (await load('post-1')).threads.single.comment;
      await controller('post-1').add('a reply', parent: parent);
      final thread = c.read(commentsProvider('post-1')).value!.threads.single;
      expect(thread.replies.single.body, 'a reply');
      expect(thread.replies.single.parentCommentId, parent.id);
    });

    test('rejects replies to replies and to other posts', () async {
      final parent = engagement.seedComment('post-1', 'parent');
      engagement.seedComment('post-1', 'reply', parentId: parent);
      final state = await load('post-1');
      final reply = state.threads.single.replies.single;
      await expectLater(
        controller('post-1').add('nested', parent: reply),
        throwsA(
          isA<PostFailure>().having(
            (f) => f.type,
            'type',
            PostFailureType.invalidReply,
          ),
        ),
      );
      await load('post-2');
      await expectLater(
        controller('post-2').add('cross', parent: state.threads.single.comment),
        throwsA(
          isA<PostFailure>().having(
            (f) => f.type,
            'type',
            PostFailureType.invalidReply,
          ),
        ),
      );
    });

    test('authors delete their own comments only', () async {
      engagement
        ..seedComment('post-1', 'theirs')
        ..seedComment('post-1', 'mine', authorId: 'user-1');
      final state = await load('post-1');
      final theirs = state.threads[0].comment;
      final mine = state.threads[1].comment;
      expect(theirs.isMine, isFalse);

      await expectLater(
        controller('post-1').delete(theirs),
        throwsA(
          isA<PostFailure>().having(
            (f) => f.type,
            'type',
            PostFailureType.notCommentAuthor,
          ),
        ),
      );
      await controller('post-1').delete(mine);
      final after = c.read(commentsProvider('post-1')).value!;
      expect(after.threads.map((t) => t.comment.body), ['theirs']);
      expect(_post(c, 'post-1').commentCount, 1);
    });

    test('deleting a parent keeps its replies under a placeholder', () async {
      final parent = engagement.seedComment(
        'post-1',
        'parent',
        authorId: 'user-1',
      );
      engagement.seedComment('post-1', 'reply', parentId: parent);
      final state = await load('post-1');
      await controller('post-1').delete(state.threads.single.comment);
      final thread = c.read(commentsProvider('post-1')).value!.threads.single;
      expect(thread.comment.isDeleted, isTrue);
      expect(thread.comment.body, isNull);
      expect(thread.replies.single.body, 'reply');

      // Reloading from the server gives the same shape.
      c.invalidate(commentsProvider('post-1'));
      final reloaded = await load('post-1');
      expect(reloaded.threads.single.comment.isDeleted, isTrue);
      expect(reloaded.threads.single.replies, hasLength(1));
    });

    test('deleting the last reply of a deleted parent hides both', () async {
      final parent = engagement.seedComment('post-1', 'p', authorId: 'user-1');
      engagement.seedComment(
        'post-1',
        'r',
        parentId: parent,
        authorId: 'user-1',
      );
      final state = await load('post-1');
      await controller('post-1').delete(state.threads.single.comment);
      final reply = c
          .read(commentsProvider('post-1'))
          .value!
          .threads
          .single
          .replies
          .single;
      await controller('post-1').delete(reply);
      expect(c.read(commentsProvider('post-1')).value!.threads, isEmpty);
    });
  });

  group('feed engagement UI', () {
    testWidgets('shows score and count, and votes update immediately', (
      tester,
    ) async {
      final engagement = FakeEngagementRepository()
        ..votes['post-1'] = {'u-a': 1, 'u-b': 1};
      await _pumpApp(
        tester,
        FakePostsRepository([
          _withVotes(fakePost(1), 2, 0).copyWith(commentCount: 7),
        ]),
        engagement,
      );
      expect(_score(tester, 'post-1'), '2');
      expect(find.text('7'), findsOneWidget);

      await tester.tap(find.byKey(const Key('upvote-post-1')));
      await tester.pumpAndSettle();
      expect(_score(tester, 'post-1'), '3');
      expect(find.byTooltip('Remove upvote'), findsOneWidget);

      await tester.tap(find.byKey(const Key('downvote-post-1')));
      await tester.pumpAndSettle();
      expect(_score(tester, 'post-1'), '1');

      await tester.tap(find.byKey(const Key('downvote-post-1')));
      await tester.pumpAndSettle();
      expect(_score(tester, 'post-1'), '2');
    });

    testWidgets('a failed vote rolls back and explains why', (tester) async {
      final engagement = FakeEngagementRepository()..voteFailure = _failure;
      await _pumpApp(
        tester,
        FakePostsRepository([fakePost(1, anonymous: true, name: 'Secret')]),
        engagement,
      );
      await tester.tap(find.byKey(const Key('upvote-post-1')));
      await tester.pumpAndSettle();
      expect(_score(tester, 'post-1'), '0');
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
      expect(find.text('Anonymous'), findsOneWidget);
      expect(find.textContaining('Secret'), findsNothing);
    });
  });

  group('comments screen', () {
    Future<FakeEngagementRepository> open(
      WidgetTester tester, {
      FakeEngagementRepository? engagement,
    }) async {
      final repo = engagement ?? FakeEngagementRepository();
      await _pumpApp(
        tester,
        FakePostsRepository([fakePost(1, anonymous: true, name: 'Secret')]),
        repo,
      );
      await tester.tap(find.byKey(const Key('comments-post-1')));
      await tester.pumpAndSettle();
      expect(find.byType(CommentsScreen), findsOneWidget);
      return repo;
    }

    testWidgets('shows loading, then the empty state', (tester) async {
      final repo = FakeEngagementRepository()..fetchGate = Completer();
      await _pumpApp(tester, FakePostsRepository([fakePost(1)]), repo);
      await tester.tap(find.byKey(const Key('comments-post-1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.fetchGate!.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('No comments yet'), findsOneWidget);
    });

    testWidgets('shows an error with retry', (tester) async {
      final repo = FakeEngagementRepository()..fetchFailure = _failure;
      await open(tester, engagement: repo);
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
      repo.fetchFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No comments yet'), findsOneWidget);
    });

    testWidgets('posts a comment and updates the feed count', (tester) async {
      await open(tester);
      await tester.enterText(find.byKey(const Key('comment-field')), ' Hi! ');
      await tester.tap(find.byKey(const Key('send-comment')));
      await tester.pumpAndSettle();
      expect(find.text('Hi!'), findsOneWidget);
      expect(find.text('Me (you)'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Anonymous'), findsOneWidget);
      expect(find.textContaining('Secret'), findsNothing);
    });

    testWidgets('empty comments show a validation message', (tester) async {
      final repo = await open(tester);
      await tester.tap(find.byKey(const Key('send-comment')));
      await tester.pumpAndSettle();
      expect(find.text('Write something first.'), findsOneWidget);
      expect(repo.addCalls, 0);
    });

    testWidgets('replies appear under the parent', (tester) async {
      final repo = FakeEngagementRepository();
      final parent = repo.seedComment('post-1', 'Parent comment');
      await open(tester, engagement: repo);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.byKey(Key('delete-comment-$parent')), findsNothing);

      await tester.tap(find.byKey(Key('reply-$parent')));
      await tester.pumpAndSettle();
      expect(find.text('Replying to Bob'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('comment-field')), 'Agreed');
      await tester.tap(find.byKey(const Key('send-comment')));
      await tester.pumpAndSettle();

      expect(find.text('Replying to Bob'), findsNothing);
      final reply = find.text('Agreed');
      expect(reply, findsOneWidget);
      expect(
        tester.getTopLeft(reply).dx,
        greaterThan(tester.getTopLeft(find.text('Parent comment')).dx),
      );
      // Replies can't be replied to.
      expect(find.widgetWithText(TextButton, 'Reply'), findsOneWidget);
    });

    testWidgets('authors can delete their own comment', (tester) async {
      final repo = FakeEngagementRepository();
      final mine = repo.seedComment('post-1', 'Oops', authorId: 'user-1');
      await open(tester, engagement: repo);
      await tester.tap(find.byKey(Key('delete-comment-$mine')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Oops'), findsNothing);
      expect(find.textContaining('No comments yet'), findsOneWidget);
      expect(repo.commentCount('post-1'), 0);
    });
  });
}
