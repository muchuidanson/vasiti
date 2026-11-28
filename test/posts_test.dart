import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/home/presentation/home_screen.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';
import 'package:vasiti/features/posts/data/supabase_posts_repository.dart';
import 'package:vasiti/features/posts/domain/post.dart';
import 'package:vasiti/features/posts/domain/post_draft.dart';
import 'package:vasiti/features/posts/domain/post_failure.dart';
import 'package:vasiti/features/posts/domain/post_rules.dart';
import 'package:vasiti/features/posts/presentation/create_post_screen.dart';
import 'package:vasiti/features/posts/presentation/feed_controller.dart';
import 'package:vasiti/features/posts/presentation/post_card.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_posts_repository.dart';

MediaAttachment _image({String name = 'a.jpg', int size = 10}) =>
    MediaAttachment(name: name, bytes: Uint8List(size), mimeType: 'image/jpeg');

MediaAttachment _video({int size = 10}) => MediaAttachment(
  name: 'clip.mp4',
  bytes: Uint8List(size),
  mimeType: 'video/mp4',
);

Future<void> _pumpApp(
  WidgetTester tester,
  FakePostsRepository posts, {
  FakeMediaPicker? picker,
  bool settle = true,
}) async {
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
        mediaPickerProvider.overrideWithValue(picker ?? FakeMediaPicker()),
      ],
      child: const VasitiApp(),
    ),
  );
  settle ? await tester.pumpAndSettle() : await tester.pump();
}

void main() {
  group('post validation', () {
    test('requires text or media', () {
      expect(validatePostDraft(const PostDraft(body: '   ')), isNotNull);
      expect(validatePostDraft(const PostDraft(body: 'hi')), isNull);
      expect(validatePostDraft(PostDraft(attachments: [_image()])), isNull);
    });

    test('enforces length, count, type and size limits', () {
      expect(
        validatePostDraft(PostDraft(body: 'a' * (PostRules.maxBodyLength + 1))),
        contains('${PostRules.maxBodyLength}'),
      );
      expect(
        validatePostDraft(
          PostDraft(attachments: List.generate(5, (_) => _image())),
        ),
        contains('up to 4'),
      );
      expect(
        validateAttachment(_image(size: PostRules.maxImageBytes + 1)),
        contains('10 MB'),
      );
      expect(
        validateAttachment(_video(size: PostRules.maxImageBytes + 1)),
        isNull,
      );
      expect(
        validateAttachment(_video(size: PostRules.maxVideoBytes + 1)),
        contains('50 MB'),
      );
      expect(
        validateAttachment(
          MediaAttachment(
            name: 'x.bmp',
            bytes: Uint8List(1),
            mimeType: 'image/bmp',
          ),
        ),
        contains('not supported'),
      );
    });

    test('resolves MIME types from the picker or the extension', () {
      expect(resolveMimeType('a.JPG', null), 'image/jpeg');
      expect(resolveMimeType('a', 'video/quicktime'), 'video/quicktime');
      expect(
        resolveMimeType('a.mov', 'application/octet-stream'),
        'video/quicktime',
      );
      expect(resolveMimeType('a.exe', null), isNull);
      expect(extensionForMime('image/png'), 'png');
    });
  });

  group('data mapping', () {
    test('feed rows never keep a name on anonymous posts', () {
      final post = postFromFeedRow({
        'id': 'p1',
        'body': null,
        'is_anonymous': true,
        'created_at': '2026-11-28T10:00:00Z',
        'author_display_name': 'Leaked Name',
        'is_mine': false,
        'media': [
          {'path': 'abc/0.mp4', 'type': 'video', 'mime': 'video/mp4'},
        ],
      });
      expect(post.authorDisplayName, isNull);
      expect(post.media.single.type, MediaType.video);
    });

    test('maps create_post errors', () {
      PostFailureType map(String message, [String? code]) =>
          mapPostgrestException(
            PostgrestException(message: message, code: code),
          ).type;
      expect(map('post_empty'), PostFailureType.empty);
      expect(map('post_too_long'), PostFailureType.tooLong);
      expect(map('too_many_media'), PostFailureType.tooManyMedia);
      expect(map('media_too_large'), PostFailureType.mediaTooLarge);
      expect(map('media_not_found'), PostFailureType.invalidMedia);
      expect(
        map('permission denied', '42501'),
        PostFailureType.notAuthenticated,
      );
      expect(map('boom'), PostFailureType.unknown);
    });

    test('random storage ids are 32 hex characters', () {
      final id = randomId(Random(1));
      expect(id, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(id, isNot(contains(testUser.id)));
    });
  });

  group('anonymous display', () {
    test('author label hides names on anonymous posts', () {
      expect(
        authorLabel(fakePost(1, anonymous: true, name: 'Alice')),
        'Anonymous',
      );
      expect(
        authorLabel(fakePost(1, anonymous: true, name: 'Alice', mine: true)),
        'Anonymous (you)',
      );
      expect(authorLabel(fakePost(1)), 'Alice');
      expect(authorLabel(fakePost(1, name: null)), unnamedAuthorLabel);
    });

    testWidgets('feed card shows Anonymous and not the name', (tester) async {
      await _pumpApp(
        tester,
        FakePostsRepository([fakePost(1, anonymous: true, name: 'Secret Sam')]),
      );
      expect(find.text('Anonymous'), findsOneWidget);
      expect(find.textContaining('Secret Sam'), findsNothing);
    });
  });

  test('relative time', () {
    final now = DateTime.utc(2026, 11, 28, 12);
    expect(relativeTime(now, now: now), 'now');
    expect(
      relativeTime(now.subtract(const Duration(minutes: 5)), now: now),
      '5m',
    );
    expect(
      relativeTime(now.subtract(const Duration(hours: 3)), now: now),
      '3h',
    );
    expect(relativeTime(now.subtract(const Duration(days: 2)), now: now), '2d');
  });

  group('feed controller', () {
    ProviderContainer container(FakePostsRepository repo) {
      final c = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(initialUser: testUser),
          ),
          postsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(c.dispose);
      c.listen(feedProvider, (_, _) {});
      return c;
    }

    test('loads newest first and pages with a cursor', () async {
      final repo = FakePostsRepository([
        for (var i = 0; i < 45; i++) fakePost(i),
      ]);
      final c = container(repo);

      var state = await c.read(feedProvider.future);
      expect(state.posts.length, FeedController.pageSize);
      expect(state.posts.first.id, 'post-0');
      expect(state.hasMore, isTrue);

      await c.read(feedProvider.notifier).loadMore();
      await c.read(feedProvider.notifier).loadMore();
      state = c.read(feedProvider).requireValue;
      expect(state.posts.length, 45);
      expect(state.hasMore, isFalse);
      expect(repo.fetchCalls.last?.id, 'post-39');
      expect(state.posts.map((p) => p.id).toSet().length, 45);

      final calls = repo.fetchCalls.length;
      await c.read(feedProvider.notifier).loadMore();
      expect(repo.fetchCalls.length, calls);
    });

    test('load-more failure keeps posts and can retry', () async {
      final repo = FakePostsRepository([
        for (var i = 0; i < 25; i++) fakePost(i),
      ]);
      final c = container(repo);
      await c.read(feedProvider.future);

      repo.fetchFailure = const PostFailure(PostFailureType.network);
      await c.read(feedProvider.notifier).loadMore();
      var state = c.read(feedProvider).requireValue;
      expect(state.posts.length, 20);
      expect(state.loadMoreFailure?.type, PostFailureType.network);

      repo.fetchFailure = null;
      await c.read(feedProvider.notifier).loadMore();
      state = c.read(feedProvider).requireValue;
      expect(state.posts.length, 25);
      expect(state.loadMoreFailure, isNull);
    });

    test('refresh failure keeps the current posts', () async {
      final repo = FakePostsRepository([fakePost(0)]);
      final c = container(repo);
      await c.read(feedProvider.future);

      repo.fetchFailure = const PostFailure(PostFailureType.network);
      await expectLater(
        c.read(feedProvider.notifier).refresh(),
        throwsA(isA<PostFailure>()),
      );
      expect(c.read(feedProvider).requireValue.posts.single.id, 'post-0');
    });
  });

  group('home feed', () {
    testWidgets('shows a loading state, then posts', (tester) async {
      final repo = FakePostsRepository([fakePost(0), fakePost(1)])
        ..fetchGate = Completer<void>();
      await _pumpApp(tester, repo, settle: false);
      await tester.pump();
      await tester.pump();
      expect(
        find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      repo.fetchGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PostCard), findsNWidgets(2));
      expect(find.text("You're all caught up"), findsOneWidget);
    });

    testWidgets('shows the empty state', (tester) async {
      await _pumpApp(tester, FakePostsRepository());
      expect(find.text('No posts yet'), findsOneWidget);
    });

    testWidgets('shows an error with retry', (tester) async {
      final repo = FakePostsRepository([fakePost(0)])
        ..fetchFailure = const PostFailure(PostFailureType.network);
      await _pumpApp(tester, repo);
      expect(find.textContaining("Can't reach the server"), findsOneWidget);

      repo.fetchFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Post number 0'), findsOneWidget);
    });

    testWidgets('pull-to-refresh shows new posts', (tester) async {
      final repo = FakePostsRepository([fakePost(1)]);
      await _pumpApp(tester, repo);
      repo.posts.insert(0, fakePost(0));

      await tester.fling(
        find.text('Post number 1'),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Post number 0'), findsOneWidget);
      expect(repo.fetchCalls.length, 2);
    });

    testWidgets('scrolling loads the next page', (tester) async {
      final repo = FakePostsRepository([
        for (var i = 0; i < 30; i++) fakePost(i),
      ]);
      await _pumpApp(tester, repo);
      await tester.scrollUntilVisible(
        find.text('Post number 29'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(repo.fetchCalls.length, 2);
      expect(find.text('Post number 29'), findsOneWidget);
    });
  });

  group('create post', () {
    Future<void> openComposer(WidgetTester tester) async {
      await tester.tap(find.text('New post'));
      await tester.pumpAndSettle();
      expect(find.byType(CreatePostScreen), findsOneWidget);
    }

    testWidgets('validates empty posts', (tester) async {
      final repo = FakePostsRepository();
      await _pumpApp(tester, repo);
      await openComposer(tester);

      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(
        find.text('Write something or add a photo or video.'),
        findsOneWidget,
      );
      expect(repo.created, isEmpty);
    });

    testWidgets('publishes an anonymous text post and refreshes the feed', (
      tester,
    ) async {
      final repo = FakePostsRepository([fakePost(5)]);
      await _pumpApp(tester, repo);
      await openComposer(tester);

      await tester.enterText(find.byType(TextField), '  Library is packed  ');
      await tester.tap(find.text('Post anonymously'));
      await tester.pump();
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(repo.created.single.isAnonymous, isTrue);
      expect(find.text('Library is packed'), findsOneWidget);
      expect(find.text('Anonymous (you)'), findsOneWidget);
    });

    testWidgets('attaches media, shows upload progress and errors', (
      tester,
    ) async {
      final repo = FakePostsRepository()
        ..createGate = Completer<void>()
        ..createFailure = const PostFailure(PostFailureType.uploadFailed);
      final picker = FakeMediaPicker()
        ..images = [_image(name: 'one.jpg'), _image(name: 'two.jpg')]
        ..video = _video();
      await _pumpApp(tester, repo, picker: picker);
      await openComposer(tester);

      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Video'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove'), findsNWidgets(3));

      await tester.tap(find.byTooltip('Remove').first);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove'), findsNWidgets(2));

      await tester.tap(find.text('Post'));
      await tester.pump();
      expect(find.text('Uploading 1 of 2…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      repo.createGate!.complete();
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't upload your media. Please try again."),
        findsOneWidget,
      );
      expect(find.byType(CreatePostScreen), findsOneWidget);

      repo.createFailure = null;
      repo.createGate = null;
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(repo.created.single.attachments.length, 2);
    });

    testWidgets('rejects oversized images when picked', (tester) async {
      final picker = FakeMediaPicker()
        ..images = [_image(size: PostRules.maxImageBytes + 1)];
      await _pumpApp(tester, FakePostsRepository(), picker: picker);
      await openComposer(tester);

      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10 MB or smaller'), findsOneWidget);
      expect(find.byTooltip('Remove'), findsNothing);
    });
  });
}
