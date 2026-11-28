import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/app/router.dart';
import 'package:vasiti/core/config/app_config.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/auth/domain/auth_status.dart';
import 'package:vasiti/features/pods/data/pods_providers.dart';
import 'package:vasiti/features/pods/data/supabase_pods_repository.dart';
import 'package:vasiti/features/pods/data/unconfigured_pods_repository.dart';
import 'package:vasiti/features/pods/domain/pod.dart';
import 'package:vasiti/features/pods/domain/pod_draft.dart';
import 'package:vasiti/features/pods/domain/pod_failure.dart';
import 'package:vasiti/features/pods/domain/pod_rules.dart';
import 'package:vasiti/features/pods/domain/pods_repository.dart';
import 'package:vasiti/features/pods/presentation/pod_chat_controller.dart';
import 'package:vasiti/features/pods/presentation/pod_chat_screen.dart';
import 'package:vasiti/features/pods/presentation/pod_failure_message.dart';
import 'package:vasiti/features/pods/presentation/pod_form_screen.dart';
import 'package:vasiti/features/pods/presentation/pod_info_screen.dart';
import 'package:vasiti/features/pods/presentation/pods_controllers.dart';
import 'package:vasiti/features/pods/presentation/pods_screen.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_pods_repository.dart';
import 'support/fake_posts_repository.dart';

const _unconfigured = AppConfig(
  supabaseUrl: '',
  supabasePublishableKey: '',
  mapTileUrl: '',
);

List<Override> _overrides(PodsRepository repo) => [
  appConfigProvider.overrideWithValue(_unconfigured),
  authRepositoryProvider.overrideWithValue(
    FakeAuthRepository(initialUser: testUser),
  ),
  postsRepositoryProvider.overrideWithValue(FakePostsRepository([])),
  podsRepositoryProvider.overrideWithValue(repo),
];

PodMember _member(String id, PodRole role, {bool isMe = false}) =>
    PodMember(id: id, role: role, joinedAt: DateTime(2026), isMe: isMe);

PodMessage _msg({bool mine = false, bool deleted = false}) => PodMessage(
  id: 'x',
  createdAt: DateTime(2026),
  isMine: mine,
  isDeleted: deleted,
  body: deleted ? null : 'hi',
);

Future<GoRouter> _pumpPods(
  WidgetTester tester,
  FakePodsRepository repo, {
  String location = AppRoutes.podsPath,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = createRouter(
    authStatus: ValueNotifier(AuthStatus.authenticated),
    initialLocation: location,
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ..._overrides(repo),
        routerProvider.overrideWithValue(router),
      ],
      child: const VasitiApp(),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

String _path(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.path;

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  group('pod rules', () {
    test('name and description lengths are trimmed and checked', () {
      expect(PodRules.validateDraft(const PodDraft(name: 'Chess')), isNull);
      expect(
        PodRules.validateDraft(const PodDraft(name: '  ab  ')),
        PodFailureType.invalidName,
      );
      expect(
        PodRules.validateDraft(PodDraft(name: 'x' * 61)),
        PodFailureType.invalidName,
      );
      expect(
        PodRules.validateDraft(PodDraft(name: 'Chess', description: 'x' * 501)),
        PodFailureType.descriptionTooLong,
      );
    });

    test('messages and emails', () {
      expect(PodRules.validateMessage(' hi '), isNull);
      expect(PodRules.validateMessage('   '), PodFailureType.invalidMessage);
      expect(
        PodRules.validateMessage('x' * 2001),
        PodFailureType.invalidMessage,
      );
      expect(PodRules.validateEmail(' a@uni.ac.ke '), isNull);
      expect(PodRules.validateEmail('nope'), PodFailureType.invalidEmail);
      expect(PodRules.validateEmail('a@b'), PodFailureType.invalidEmail);
    });

    test('owners and admins moderate within their role', () {
      final owner = _member('o', PodRole.owner);
      final admin = _member('a', PodRole.admin);
      final member = _member('m', PodRole.member);
      final me = _member('me', PodRole.admin, isMe: true);

      expect(PodRules.canRemove(PodRole.owner, admin), isTrue);
      expect(PodRules.canRemove(PodRole.owner, member), isTrue);
      expect(PodRules.canRemove(PodRole.admin, member), isTrue);
      expect(PodRules.canRemove(PodRole.admin, admin), isFalse);
      expect(PodRules.canRemove(PodRole.admin, owner), isFalse);
      expect(PodRules.canRemove(PodRole.member, member), isFalse);
      expect(PodRules.canRemove(PodRole.admin, me), isFalse);

      expect(PodRules.canChangeRole(PodRole.owner, member), isTrue);
      expect(PodRules.canChangeRole(PodRole.owner, admin), isTrue);
      expect(PodRules.canChangeRole(PodRole.owner, owner), isFalse);
      expect(PodRules.canChangeRole(PodRole.admin, member), isFalse);

      expect(
        PodRules.canDeleteMessage(PodRole.member, _msg(mine: true)),
        isTrue,
      );
      expect(PodRules.canDeleteMessage(PodRole.member, _msg()), isFalse);
      expect(PodRules.canDeleteMessage(PodRole.admin, _msg()), isTrue);
      expect(PodRules.canDeleteMessage(PodRole.owner, _msg()), isTrue);
      expect(
        PodRules.canDeleteMessage(PodRole.owner, _msg(deleted: true)),
        isFalse,
      );
    });
  });

  group('data mapping', () {
    test('pod rows carry no user ids and tolerate missing fields', () {
      final pod = podFromRow({
        'id': 'p1',
        'name': 'Chess',
        'description': null,
        'visibility': 'public',
        'member_count': 3,
        'my_role': 'admin',
        'has_pending_invite': false,
        'is_removed': false,
        'last_message_at': '2026-11-29T09:00:00Z',
        'created_at': '2026-11-28T09:00:00Z',
      });
      expect(pod.visibility, PodVisibility.public);
      expect(pod.myRole, PodRole.admin);
      expect(pod.canManage, isTrue);
      expect(pod.lastMessageAt, DateTime.utc(2026, 11, 29, 9));

      final minimal = podFromRow({
        'id': 'p2',
        'name': 'Study',
        'visibility': 'weird',
        'created_at': '2026-11-28T09:00:00Z',
      });
      expect(minimal.visibility, PodVisibility.private);
      expect(minimal.isMember, isFalse);
      expect(minimal.memberCount, 0);
    });

    test('members, invites and messages', () {
      final m = memberFromRow({
        'member_id': 'm1',
        'display_name': 'Ivy',
        'role': 'owner',
        'joined_at': '2026-11-28T09:00:00Z',
        'is_me': true,
      });
      expect((m.id, m.role, m.isMe), ('m1', PodRole.owner, true));

      final i = inviteFromRow({
        'invite_id': 'i1',
        'pod_id': 'p1',
        'pod_name': 'Chess',
        'pod_description': null,
        'visibility': 'private',
        'member_count': 4,
        'invited_by_display_name': 'Olivia',
        'created_at': '2026-11-28T09:00:00Z',
      });
      expect((i.podName, i.invitedByDisplayName), ('Chess', 'Olivia'));

      final msg = messageFromRow({
        'id': 'x',
        'body': null,
        'author_display_name': null,
        'is_mine': false,
        'is_deleted': true,
        'created_at': '2026-11-28T09:00:00Z',
      });
      expect(msg.isDeleted, isTrue);
      expect(msg.body, isNull);
    });

    test('database errors map to failures', () {
      PodFailureType map(String message, [String code = 'P0001']) =>
          mapPodException(PostgrestException(message: message, code: code))
              .type;
      expect(map('pod_full', '23514'), PodFailureType.podFull);
      expect(map('not_pod_member', '42501'), PodFailureType.notMember);
      expect(map('removed_from_pod', '42501'), PodFailureType.removedFromPod);
      expect(map('owner_cannot_leave'), PodFailureType.ownerCannotLeave);
      expect(map('invalid_email', '22023'), PodFailureType.invalidEmail);
      expect(
        map('permission denied', '42501'),
        PodFailureType.notAuthenticated,
      );
      expect(map('boom'), PodFailureType.unknown);
    });

    test('broadcasts and cursors', () {
      expect(idFromBroadcast({'id': 'a', 'op': 'insert'}), 'a');
      expect(
        idFromBroadcast({
          'payload': {'id': 'b'},
        }),
        'b',
      );
      expect(idFromBroadcast({'op': 'delete'}), isNull);
      expect(SupabasePodsRepository.topicFor('p1'), 'pod:p1');
      expect(cursorParams(null), {
        'p_before_created_at': null,
        'p_before_id': null,
      });
      expect(cursorParams(PodCursor(createdAt: DateTime.utc(2026), id: 'z')), {
        'p_before_created_at': '2026-01-01T00:00:00.000Z',
        'p_before_id': 'z',
      });
    });

    test('unconfigured repository fails clearly', () async {
      const repo = UnconfiguredPodsRepository();
      await expectLater(
        repo.fetchMyPods(),
        throwsA(
          isA<PodFailure>().having(
            (f) => f.type,
            'type',
            PodFailureType.notConfigured,
          ),
        ),
      );
      expect(await repo.signals('p').isEmpty, isTrue);
    });
  });

  group('actions', () {
    late FakePodsRepository repo;
    late ProviderContainer c;

    setUp(() {
      repo = FakePodsRepository()..addAccount('ivy@uni-a.ac.ke', 'ivy', 'Ivy');
      c = ProviderContainer(overrides: _overrides(repo));
      addTearDown(c.dispose);
    });

    PodActions actions() => c.read(podActionsProvider);

    test('create validates locally and makes the creator owner', () async {
      await expectLater(
        actions().create(const PodDraft(name: 'ab')),
        throwsA(isA<PodFailure>()),
      );
      final id = await actions().create(
        const PodDraft(name: ' Chess ', visibility: PodVisibility.private),
      );
      final pod = await repo.fetchPod(id);
      expect(
        (pod.name, pod.myRole, pod.isPrivate),
        ('Chess', PodRole.owner, true),
      );
    });

    test('invites look the same whether or not the account exists', () async {
      final pod = await actions().create(const PodDraft(name: 'Chess'));
      await expectLater(
        actions().invite(pod, 'not an email'),
        throwsA(
          isA<PodFailure>().having(
            (f) => f.type,
            'type',
            PodFailureType.invalidEmail,
          ),
        ),
      );
      expect(repo.inviteCalls, isEmpty);
      await actions().invite(pod, ' IVY@uni-a.ac.ke ');
      await actions().invite(pod, 'nobody@nowhere.com');
      expect(repo.inviteCalls, ['IVY@uni-a.ac.ke', 'nobody@nowhere.com']);
      expect(repo.pendingInvites(pod), 1);
      await actions().revokeInvite(pod, 'ivy@uni-a.ac.ke');
      await actions().revokeInvite(pod, 'nobody@nowhere.com');
      expect(repo.pendingInvites(pod), 0);
    });

    test('join, leave and accept refresh my pods', () async {
      final public = repo.seedPod('Chess');
      final private = repo.seedPod('Study', visibility: PodVisibility.private);
      final invite = repo.seedInvite(private, 'user-1');
      c.listen(myPodsProvider, (_, _) {});
      expect(await c.read(myPodsProvider.future), isEmpty);

      await actions().join(public);
      expect((await c.read(myPodsProvider.future)).map((p) => p.name), [
        'Chess',
      ]);
      final invites = await c.read(podInvitesProvider.future);
      expect(invites.single.id, invite);
      await actions().respond(invites.single, accept: true);
      expect((await c.read(myPodsProvider.future)).map((p) => p.name).toSet(), {
        'Chess',
        'Study',
      });

      await actions().leave(public);
      expect((await c.read(myPodsProvider.future)).map((p) => p.name), [
        'Study',
      ]);
    });

    test(
      'private pods cannot be joined; removed members cannot rejoin',
      () async {
        final private = repo.seedPod(
          'Study',
          visibility: PodVisibility.private,
        );
        await expectLater(actions().join(private), throwsA(isA<PodFailure>()));
        final public = repo.seedPod('Chess');
        await actions().join(public);
        repo.kick(public, 'user-1');
        await expectLater(
          actions().join(public),
          throwsA(
            isA<PodFailure>().having(
              (f) => f.type,
              'type',
              PodFailureType.removedFromPod,
            ),
          ),
        );
      },
    );

    test('a full pod rejects joins', () async {
      repo.maxMembers = 1;
      final public = repo.seedPod('Chess');
      await expectLater(
        actions().join(public),
        throwsA(
          isA<PodFailure>().having(
            (f) => f.type,
            'type',
            PodFailureType.podFull,
          ),
        ),
      );
    });

    test('roles: owner promotes and removes; admin limits apply', () async {
      final pod = await actions().create(const PodDraft(name: 'Chess'));
      repo
        ..seedMember(pod, 'ivy')
        ..seedMember(pod, 'sam');
      var members = await c.read(podMembersProvider(pod).future);
      final ivy = members.firstWhere(
        (m) => !m.isMe && m.role == PodRole.member,
      );
      await actions().setRole(pod, ivy, PodRole.admin);
      members = await c.read(podMembersProvider(pod).future);
      expect(members.where((m) => m.role == PodRole.admin), hasLength(1));

      final owner = members.firstWhere((m) => m.isMe);
      await expectLater(
        actions().removeMember(pod, owner),
        throwsA(isA<PodFailure>()),
      );
      final sam = members.lastWhere((m) => m.role == PodRole.member);
      await actions().removeMember(pod, sam);
      members = await c.read(podMembersProvider(pod).future);
      expect(members, hasLength(2));
      await expectLater(actions().leave(pod), throwsA(isA<PodFailure>()));
    });

    test('discover searches public pods and pages', () async {
      for (var i = 0; i < 25; i++) {
        repo.seedPod('Pod $i');
      }
      repo.seedPod('Hidden', visibility: PodVisibility.private);
      c.listen(discoverPodsProvider, (_, _) {});
      var state = await c.read(discoverPodsProvider.future);
      expect(state.pods, hasLength(20));
      expect(state.hasMore, isTrue);
      await c.read(discoverPodsProvider.notifier).loadMore();
      state = c.read(discoverPodsProvider).requireValue;
      expect(state.pods, hasLength(25));
      expect(state.pods.any((p) => p.name == 'Hidden'), isFalse);
      await c.read(discoverPodsProvider.notifier).search('pod 2');
      state = c.read(discoverPodsProvider).requireValue;
      expect(state.pods.map((p) => p.name).toSet(), {
        'Pod 2',
        'Pod 20',
        'Pod 21',
        'Pod 22',
        'Pod 23',
        'Pod 24',
      });
    });
  });

  group('chat controller', () {
    late FakePodsRepository repo;
    late ProviderContainer c;
    late String pod;

    setUp(() {
      repo = FakePodsRepository()..names['owner-1'] = 'Olivia';
      pod = repo.seedPod('Chess');
      repo.seedMember(pod, 'user-1');
      for (var i = 0; i < 60; i++) {
        repo.seedMessage(pod, 'owner-1', 'm$i');
      }
      c = ProviderContainer(overrides: _overrides(repo));
      addTearDown(c.dispose);
      c.listen(podChatProvider(pod), (_, _) {});
    });

    PodChatController ctl() => c.read(podChatProvider(pod).notifier);
    Future<PodChatState> load() => c.read(podChatProvider(pod).future);
    PodChatState state() => c.read(podChatProvider(pod)).requireValue;

    test('loads newest first, pages older, and listens live', () async {
      final first = await load();
      expect(first.messages, hasLength(50));
      expect(first.messages.first.body, 'm59');
      expect(first.hasMore, isTrue);
      expect(repo.hasListener(pod), isTrue);
      await ctl().loadMore();
      expect(state().messages, hasLength(60));
      expect(state().messages.last.body, 'm0');
      expect(state().hasMore, isFalse);
    });

    test('send shows the message at once, then confirms it', () async {
      await load();
      final future = ctl().send('  hello  ');
      expect(state().messages.first.isPending, isTrue);
      expect(state().messages.first.body, 'hello');
      await future;
      expect(state().messages.first.isPending, isFalse);
      expect(state().messages.first.isMine, isTrue);
      expect(state().messages.where((m) => m.body == 'hello'), hasLength(1));
    });

    test('a failed send is rolled back', () async {
      await load();
      repo.sendFailure = const PodFailure(PodFailureType.network);
      await expectLater(ctl().send('hello'), throwsA(isA<PodFailure>()));
      expect(state().messages.any((m) => m.body == 'hello'), isFalse);
      await expectLater(ctl().send('   '), throwsA(isA<PodFailure>()));
    });

    test('live messages appear and deletions show as deleted', () async {
      await load();
      final id = repo.seedMessage(pod, 'owner-1', 'live one');
      repo.emit(pod, PodMessageChanged(id));
      await pumpEventQueue();
      expect(state().messages.first.body, 'live one');
      expect(state().messages.first.authorDisplayName, 'Olivia');

      await expectLater(
        ctl().delete(state().messages.first),
        throwsA(isA<PodFailure>()),
      );
      await ctl().send('mine');
      await ctl().delete(state().messages.first);
      expect(state().messages.first.isDeleted, isTrue);
      expect(state().messages.first.body, isNull);
    });

    test('a removed member loses access immediately', () async {
      await load();
      repo.kick(pod, 'user-1');
      repo.emit(pod, const PodMembersChanged());
      await pumpEventQueue();
      final value = c.read(podChatProvider(pod));
      expect(value.hasError, isTrue);
      expect((value.error! as PodFailure).type, PodFailureType.notMember);
      await expectLater(repo.fetchMessages(pod), throwsA(isA<PodFailure>()));
    });

    test('resync reloads from the newest page without gaps', () async {
      await load();
      await ctl().loadMore();
      expect(state().messages, hasLength(60));
      for (var i = 0; i < 55; i++) {
        repo.seedMessage(pod, 'owner-1', 'n$i');
      }
      repo.emit(pod, const PodResync());
      await pumpEventQueue();
      expect(state().messages, hasLength(50));
      expect(state().messages.first.body, 'n54');
      expect(state().hasMore, isTrue);
      await ctl().loadMore();
      final bodies = state().messages.map((m) => m.body).toList();
      expect(bodies.sublist(50, 56), ['n4', 'n3', 'n2', 'n1', 'n0', 'm59']);
    });
  });

  group('screens', () {
    late FakePodsRepository repo;

    setUp(() {
      repo = FakePodsRepository()
        ..addAccount('ivy@uni-a.ac.ke', 'ivy', 'Ivy')
        ..names['owner-1'] = 'Olivia';
    });

    testWidgets(
      'pods tab shows invites, my pods and discovery; join opens chat',
      (tester) async {
        final mine = repo.seedPod('Mine');
        repo.seedMember(mine, 'user-1');
        final private = repo.seedPod(
          'Secret',
          visibility: PodVisibility.private,
        );
        final invite = repo.seedInvite(private, 'user-1');
        final chess = repo.seedPod('Chess');
        await _pumpPods(tester, repo);

        expect(find.text('Invites'), findsOneWidget);
        expect(find.byKey(Key('invite-$invite')), findsOneWidget);
        expect(find.byKey(Key('pod-$mine')), findsWidgets);
        expect(find.text('Secret'), findsOneWidget);

        await _tap(tester, 'join-$chess');
        expect(find.byType(PodChatScreen), findsOneWidget);
        expect(find.text('No messages yet. Say hello.'), findsOneWidget);
      },
    );

    testWidgets('accepting an invite moves the pod to my pods', (tester) async {
      final private = repo.seedPod('Secret', visibility: PodVisibility.private);
      final invite = repo.seedInvite(private, 'user-1');
      await _pumpPods(tester, repo);
      expect(find.text("You haven't joined any pods yet."), findsOneWidget);
      await _tap(tester, 'accept-$invite');
      expect(find.text('Invites'), findsNothing);
      expect(find.byKey(Key('pod-$private')), findsOneWidget);
    });

    testWidgets('empty and error states', (tester) async {
      repo.readFailure = const PodFailure(PodFailureType.network);
      await _pumpPods(tester, repo);
      expect(
        find.text(podFailureMessage(PodFailureType.network)),
        findsNWidgets(2),
      );
      repo.readFailure = null;
      await tester.tap(find.text('Try again').first);
      await tester.pumpAndSettle();
      expect(find.text("You haven't joined any pods yet."), findsOneWidget);
    });

    testWidgets('create a pod, then chat in it', (tester) async {
      final router = await _pumpPods(tester, repo);
      await _tap(tester, 'create-pod');
      expect(find.byType(PodFormScreen), findsOneWidget);
      await _enter(tester, 'pod-name', 'ab');
      await _tap(tester, 'save-pod');
      expect(
        find.text(podFailureMessage(PodFailureType.invalidName)),
        findsOneWidget,
      );
      await _enter(tester, 'pod-name', 'Study Circle');
      await tester.tap(find.text('Private'));
      await tester.pump();
      await _tap(tester, 'save-pod');
      expect(find.byType(PodChatScreen), findsOneWidget);
      expect(find.text('Study Circle'), findsOneWidget);
      expect(_path(router), isNot(AppRoutes.createPodPath));

      await _enter(tester, 'message-field', 'Hello pod');
      await _tap(tester, 'send-message');
      expect(find.text('Hello pod'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
    });

    testWidgets('live messages appear; removal ends access', (tester) async {
      final pod = repo.seedPod('Chess');
      repo.seedMember(pod, 'user-1');
      await _pumpPods(tester, repo, location: '/pods/$pod');
      final id = repo.seedMessage(pod, 'owner-1', 'Welcome!');
      repo.emit(pod, PodMessageChanged(id));
      await tester.pumpAndSettle();
      expect(find.text('Welcome!'), findsOneWidget);
      expect(find.byKey(Key('delete-$id')), findsNothing);

      repo.kick(pod, 'user-1');
      repo.emit(pod, const PodMembersChanged());
      await tester.pumpAndSettle();
      expect(find.text('Welcome!'), findsNothing);
      expect(find.byKey(const Key('message-field')), findsNothing);
    });

    testWidgets('non-members see a join prompt, not messages', (tester) async {
      final pod = repo.seedPod('Chess');
      repo.seedMessage(pod, 'owner-1', 'members only');
      await _pumpPods(tester, repo, location: '/pods/$pod');
      expect(find.text('members only'), findsNothing);
      expect(find.text('Join to read and send messages.'), findsOneWidget);
      await _tap(tester, 'join-pod');
      expect(find.text('members only'), findsOneWidget);
    });

    testWidgets('owners and admins delete any message', (tester) async {
      final pod = repo.seedPod('Chess');
      repo.seedMember(pod, 'user-1', role: PodRole.admin);
      final id = repo.seedMessage(pod, 'owner-1', 'spam');
      await _pumpPods(tester, repo, location: '/pods/$pod');
      await _tap(tester, 'delete-$id');
      await _tap(tester, 'confirm-delete-message');
      expect(find.text('spam'), findsNothing);
      expect(find.text('Message deleted'), findsOneWidget);
    });

    testWidgets('owner invites generically, promotes and removes members', (
      tester,
    ) async {
      final pod = repo.seedPod('Chess', ownerId: 'user-1');
      repo
        ..names['sam'] = 'Sam'
        ..seedMember(pod, 'ivy')
        ..seedMember(pod, 'sam');
      await _pumpPods(tester, repo, location: '/pods/$pod');
      await _tap(tester, 'pod-info');
      expect(find.byType(PodInfoScreen), findsOneWidget);
      expect(find.byKey(const Key('leave-pod')), findsNothing);

      await _enter(tester, 'invite-email', 'nobody@nowhere.com');
      await _tap(tester, 'send-invite');
      expect(find.text(podInviteSentMessage), findsOneWidget);
      expect(repo.inviteCalls, ['nobody@nowhere.com']);

      await tester.tap(find.byKey(const Key('member-menu-m-3')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make admin'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Admin · Joined'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('member-menu-m-4')));
      await tester.tap(find.byKey(const Key('member-menu-m-4')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove from pod'));
      await tester.pumpAndSettle();
      await _tap(tester, 'confirm-action');
      expect(find.text('Sam'), findsNothing);
    });

    testWidgets('members can leave; admins can edit', (tester) async {
      final pod = repo.seedPod('Chess');
      repo.seedMember(pod, 'user-1', role: PodRole.admin);
      final router = await _pumpPods(tester, repo, location: '/pods/$pod/info');
      await _tap(tester, 'edit-pod');
      expect(find.byType(PodFormScreen), findsOneWidget);
      await _enter(tester, 'pod-name', 'Chess Club');
      await _tap(tester, 'save-pod');
      expect(find.text('Chess Club'), findsOneWidget);

      await _tap(tester, 'leave-pod');
      await _tap(tester, 'confirm-action');
      expect(_path(router), AppRoutes.podsPath);
      expect(find.text("You haven't joined any pods yet."), findsOneWidget);
    });

    testWidgets('private pods are not found by outsiders', (tester) async {
      final pod = repo.seedPod('Secret', visibility: PodVisibility.private);
      await _pumpPods(tester, repo, location: '/pods/$pod');
      expect(
        find.text(podFailureMessage(PodFailureType.notFound)),
        findsOneWidget,
      );
    });

    testWidgets('unconfigured backend shows a clear error', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = createRouter(
        authStatus: ValueNotifier(AuthStatus.authenticated),
        initialLocation: AppRoutes.podsPath,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ..._overrides(const UnconfiguredPodsRepository()),
            routerProvider.overrideWithValue(router),
          ],
          child: const VasitiApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PodsScreen), findsOneWidget);
      expect(
        find.text(podFailureMessage(PodFailureType.notConfigured)),
        findsNWidgets(2),
      );
    });
  });
}
