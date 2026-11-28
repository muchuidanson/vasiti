import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vasiti/app/app.dart';
import 'package:vasiti/core/config/app_config.dart';
import 'package:vasiti/features/around_you/data/activities_providers.dart';
import 'package:vasiti/features/around_you/data/supabase_activities_repository.dart';
import 'package:vasiti/features/around_you/domain/activities_repository.dart';
import 'package:vasiti/features/around_you/domain/activity.dart';
import 'package:vasiti/features/around_you/domain/activity_draft.dart';
import 'package:vasiti/features/around_you/domain/activity_failure.dart';
import 'package:vasiti/features/around_you/domain/activity_rules.dart';
import 'package:vasiti/features/around_you/domain/location_service.dart';
import 'package:vasiti/features/around_you/presentation/activities_map_controller.dart';
import 'package:vasiti/features/around_you/presentation/activity_form_controller.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';

import 'support/fake_activities_repository.dart';
import 'support/fake_auth_repository.dart';
import 'support/fake_posts_repository.dart';

final _now = DateTime(2026, 11, 28, 12);
const _nairobi = GeoPoint(-1.2864, 36.8172);
const _box = GeoBounds(south: -1.4, west: 36.7, north: -1.2, east: 36.9);

Activity _activity(
  String id, {
  String? title,
  GeoPoint location = _nairobi,
  Duration startIn = const Duration(hours: 1),
  Duration length = const Duration(hours: 2),
  String? host = 'Dana',
  String? placeName,
}) => Activity(
  id: id,
  title: title ?? 'Activity $id',
  location: location,
  startsAt: _now.add(startIn),
  endsAt: _now.add(startIn + length),
  phase: ActivityPhase.upcoming,
  hostDisplayName: host,
  placeName: placeName,
);

ActivityDraft _draft({
  String title = 'Study group',
  String description = '',
  String placeName = '',
  GeoPoint? location = _nairobi,
  DateTime? startsAt,
  DateTime? endsAt,
}) => ActivityDraft(
  title: title,
  description: description,
  placeName: placeName,
  location: location,
  startsAt: startsAt ?? _now.add(const Duration(hours: 1)),
  endsAt: endsAt,
);

List<Override> _overrides(
  FakeActivitiesRepository repo, {
  FakeLocationService? location,
  DateTime Function()? clock,
}) => [
  appConfigProvider.overrideWithValue(
    const AppConfig(
      supabaseUrl: '',
      supabasePublishableKey: '',
      mapTileUrl: '',
    ),
  ),
  authRepositoryProvider.overrideWithValue(
    FakeAuthRepository(initialUser: testUser),
  ),
  postsRepositoryProvider.overrideWithValue(FakePostsRepository([])),
  activitiesRepositoryProvider.overrideWithValue(repo),
  locationServiceProvider.overrideWithValue(location ?? FakeLocationService()),
  clockProvider.overrideWithValue(clock ?? () => _now),
];

const _settle = Duration(milliseconds: 500);

Future<void> _openAroundYou(
  WidgetTester tester,
  FakeActivitiesRepository repo, {
  FakeLocationService? location,
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(repo, location: location, clock: clock),
      child: const VasitiApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Around You'),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(_settle);
  await tester.pumpAndSettle();
}

void main() {
  group('activity rules', () {
    test('a complete draft is valid', () {
      expect(ActivityRules.validate(_draft(), _now), isNull);
      expect(
        ActivityRules.validate(
          _draft(endsAt: _now.add(const Duration(days: 2))),
          _now,
        ),
        isNull,
      );
    });

    test('title, description and place name lengths', () {
      expect(
        ActivityRules.validate(_draft(title: '  ab  '), _now),
        ActivityFailureType.invalidTitle,
      );
      expect(
        ActivityRules.validate(_draft(title: 'x' * 81), _now),
        ActivityFailureType.invalidTitle,
      );
      expect(
        ActivityRules.validate(_draft(description: 'x' * 1001), _now),
        ActivityFailureType.descriptionTooLong,
      );
      expect(
        ActivityRules.validate(_draft(placeName: 'x' * 121), _now),
        ActivityFailureType.placeNameTooLong,
      );
    });

    test('coordinates must be present, finite and in range', () {
      for (final bad in [
        null,
        const GeoPoint(91, 0),
        const GeoPoint(-91, 0),
        const GeoPoint(0, 181),
        const GeoPoint(0, -181),
        const GeoPoint(double.nan, 0),
        const GeoPoint(0, double.infinity),
      ]) {
        expect(
          ActivityRules.validate(_draft(location: bad), _now),
          ActivityFailureType.invalidCoordinates,
          reason: '$bad',
        );
      }
      expect(const GeoPoint(-90, 180).isValid, isTrue);
    });

    test('start and end times', () {
      expect(
        ActivityRules.validate(
          _draft(startsAt: _now.subtract(const Duration(hours: 2))),
          _now,
        ),
        ActivityFailureType.invalidStartTime,
      );
      expect(
        ActivityRules.validate(
          _draft(startsAt: _now.add(const Duration(days: 400))),
          _now,
        ),
        ActivityFailureType.invalidStartTime,
      );
      expect(
        ActivityRules.validate(
          _draft(endsAt: _now.add(const Duration(minutes: 30))),
          _now,
        ),
        ActivityFailureType.invalidEndTime,
        reason: 'end before start',
      );
      expect(
        ActivityRules.validate(
          _draft(endsAt: _now.add(const Duration(days: 9))),
          _now,
        ),
        ActivityFailureType.invalidEndTime,
        reason: 'longer than 7 days',
      );
      expect(
        ActivityRules.validate(
          _draft(
            startsAt: _now.subtract(const Duration(minutes: 50)),
            endsAt: _now.subtract(const Duration(minutes: 10)),
          ),
          _now,
        ),
        ActivityFailureType.invalidEndTime,
        reason: 'already over',
      );
    });

    test('an unchanged past start is allowed when editing a live activity', () {
      final start = _now.subtract(const Duration(hours: 2));
      final draft = _draft(
        startsAt: start,
        endsAt: _now.add(const Duration(hours: 1)),
      );
      expect(
        ActivityRules.validate(draft, _now),
        ActivityFailureType.invalidStartTime,
      );
      expect(ActivityRules.validate(draft, _now, originalStart: start), isNull);
    });
  });

  group('lifecycle', () {
    test('upcoming, live, ended and cancelled', () {
      final a = _activity('1');
      expect(a.phaseAt(_now), ActivityPhase.upcoming);
      expect(a.phaseAt(_now.add(const Duration(hours: 1))), ActivityPhase.live);
      expect(
        a.phaseAt(_now.add(const Duration(hours: 2, minutes: 59))),
        ActivityPhase.live,
      );
      expect(
        a.phaseAt(_now.add(const Duration(hours: 3))),
        ActivityPhase.ended,
      );
      final cancelled = Activity(
        id: 'c',
        title: 'Cancelled',
        location: _nairobi,
        startsAt: a.startsAt,
        endsAt: a.endsAt,
        phase: ActivityPhase.cancelled,
        isMine: true,
      );
      expect(cancelled.phaseAt(_now), ActivityPhase.cancelled);
      expect(cancelled.canManageAt(_now), isFalse);
    });

    test('only hosts manage, and only before the end', () {
      final mine = Activity(
        id: 'm',
        title: 'Mine',
        location: _nairobi,
        startsAt: _now,
        endsAt: _now.add(const Duration(hours: 1)),
        phase: ActivityPhase.live,
        isMine: true,
      );
      expect(mine.canManageAt(_now), isTrue);
      expect(mine.canManageAt(_now.add(const Duration(hours: 1))), isFalse);
      expect(_activity('x').canManageAt(_now), isFalse);
    });
  });

  group('geography', () {
    test('bounds contain points, including across the antimeridian', () {
      expect(_box.contains(_nairobi), isTrue);
      expect(_box.contains(const GeoPoint(0, 36.8)), isFalse);
      const pacific = GeoBounds(south: -20, west: 179, north: -10, east: -179);
      expect(pacific.contains(const GeoPoint(-17, 179.5)), isTrue);
      expect(pacific.contains(const GeoPoint(-17, -179.5)), isTrue);
      expect(pacific.contains(const GeoPoint(-17, 0)), isFalse);
    });
  });

  group('data mapping', () {
    test('rows map to activities without host ids', () {
      final a = activityFromRow({
        'id': 'a1',
        'title': 'Coffee',
        'description': null,
        'category': 'food',
        'place_name': 'Cafe',
        'latitude': -1.29,
        'longitude': 36,
        'starts_at': '2026-11-28T10:00:00+00:00',
        'ends_at': '2026-11-28T12:00:00+00:00',
        'phase': 'live',
        'host_display_name': 'Dana',
        'is_mine': false,
        'distance_m': 120.5,
      });
      expect(a.category, ActivityCategory.food);
      expect(a.location, const GeoPoint(-1.29, 36));
      expect(a.phase, ActivityPhase.live);
      expect(a.hostDisplayName, 'Dana');
      expect(a.distanceMeters, 120.5);
      expect(a.startsAt.isUtc, isTrue);
    });

    test('drafts are trimmed and sent in UTC without any user id', () {
      final params = draftParams(
        _draft(title: '  Study  ', placeName: ' Library '),
      );
      expect(params['p_title'], 'Study');
      expect(params['p_place_name'], 'Library');
      expect(params['p_starts_at'], endsWith('Z'));
      expect(params['p_ends_at'], isNull);
      expect(
        params.keys.where((k) => k.contains('host') || k.contains('user')),
        isEmpty,
      );
    });

    test('server errors map to failures', () {
      ActivityFailureType map(String message, [String code = 'P0001']) =>
          mapActivityException(PostgrestException(message: message, code: code))
              .type;
      expect(
        map('invalid_coordinates'),
        ActivityFailureType.invalidCoordinates,
      );
      expect(map('invalid_end_time'), ActivityFailureType.invalidEndTime);
      expect(map('not_activity_host'), ActivityFailureType.notHost);
      expect(map('activity_ended'), ActivityFailureType.ended);
      expect(map('activity_cancelled'), ActivityFailureType.cancelled);
      expect(map('activity_not_found'), ActivityFailureType.notFound);
      expect(
        map('permission denied for function create_activity', '42501'),
        ActivityFailureType.notAuthenticated,
      );
      expect(map('weird'), ActivityFailureType.unknown);
    });

    test('broadcast payloads give the activity id in either shape', () {
      expect(activityIdFromBroadcast({'id': 'a1', 'op': 'insert'}), 'a1');
      expect(
        activityIdFromBroadcast({
          'event': 'activity_changed',
          'payload': {'id': 'a2', 'op': 'update'},
        }),
        'a2',
      );
      expect(activityIdFromBroadcast({'payload': 'junk'}), isNull);
    });
  });

  group('map controller', () {
    late FakeActivitiesRepository repo;
    late ProviderContainer c;
    var now = _now;

    void setUpContainer({FakeLocationService? location}) {
      now = _now;
      repo = FakeActivitiesRepository(clock: () => now);
      c = ProviderContainer(
        overrides: _overrides(repo, location: location, clock: () => now),
      );
      c.listen(activitiesMapProvider, (_, _) {});
    }

    ActivitiesMapState state() => c.read(activitiesMapProvider);
    ActivitiesMapController ctl() => c.read(activitiesMapProvider.notifier);

    testWidgets('loads the viewport after a debounce, nearest first', (
      tester,
    ) async {
      setUpContainer();
      repo
        ..add(_activity('near', host: 'Dana'))
        ..add(_activity('outside', location: const GeoPoint(10, 10)));
      ctl().setViewport(_box, _nairobi);
      ctl().setViewport(_box, const GeoPoint(-1.3, 36.8));
      expect(repo.fetchCount, 0);
      await tester.pump(_settle);
      expect(repo.fetchCount, 1, reason: 'quick pans coalesce');
      expect(state().activities.map((a) => a.id), ['near']);
      expect(repo.lastNear, const GeoPoint(-1.3, 36.8));
      expect(state().isEmpty, isFalse);
      c.dispose();
    });

    testWidgets('empty and error states; failures keep markers and retry', (
      tester,
    ) async {
      setUpContainer();
      ctl().setViewport(_box, _nairobi);
      await tester.pump(_settle);
      expect(state().isEmpty, isTrue);

      repo.add(_activity('a'));
      await ctl().load();
      expect(state().activities, hasLength(1));

      repo.fetchFailure = const ActivityFailure(ActivityFailureType.network);
      await ctl().load();
      expect(state().failure?.type, ActivityFailureType.network);
      expect(state().activities, hasLength(1));

      repo.fetchFailure = null;
      await ctl().load();
      expect(state().failure, isNull);
      c.dispose();
    });

    testWidgets('live events reload once per burst and on reconnect', (
      tester,
    ) async {
      setUpContainer();
      ctl().setViewport(_box, _nairobi);
      await tester.pump(_settle);
      expect(repo.hasListener, isTrue);
      final before = repo.fetchCount;

      repo.add(_activity('new'));
      for (var i = 0; i < 5; i++) {
        repo.emit(const ActivityChanged('new'));
      }
      await tester.pump(_settle);
      expect(repo.fetchCount, before + 1, reason: 'duplicates coalesce');
      expect(state().activities.map((a) => a.id), ['new']);

      repo.emit(const ActivitiesResync());
      await tester.pump(_settle);
      expect(repo.fetchCount, before + 2);
      c.dispose();
      expect(repo.hasListener, isFalse, reason: 'channel closes on dispose');
    });

    testWidgets('cancelled and ended activities leave the map', (tester) async {
      setUpContainer();
      repo
        ..add(_activity('short', length: const Duration(minutes: 30)))
        ..add(_activity('long'), hostId: 'user-1');
      ctl().setViewport(_box, _nairobi);
      await tester.pump(_settle);
      expect(state().activities, hasLength(2));

      now = _now.add(const Duration(hours: 1, minutes: 31));
      await tester.pump(ActivitiesMapController.expiryCheckInterval);
      expect(state().activities.map((a) => a.id), ['long']);

      await c.read(activityFormProvider.notifier).cancel('long');
      await tester.pump();
      expect(state().activities, isEmpty);
      c.dispose();
    });

    testWidgets('location is optional and sorts around the user', (
      tester,
    ) async {
      final location = FakeLocationService(
        location: const GeoPoint(-1.28, 36.82),
      );
      setUpContainer(location: location);
      expect(await ctl().locate(prompt: false), isNull);
      expect(location.promptCount, 0, reason: 'never asks silently');

      location.failure = const LocationFailure(LocationFailureType.denied);
      await expectLater(
        ctl().locate(prompt: true),
        throwsA(isA<LocationFailure>()),
      );
      expect(state().userLocation, isNull);

      location.failure = null;
      expect(await ctl().locate(prompt: true), const GeoPoint(-1.28, 36.82));
      ctl().setViewport(_box, _nairobi);
      await tester.pump(_settle);
      expect(repo.lastNear, const GeoPoint(-1.28, 36.82));
      c.dispose();
    });
  });

  group('ownership', () {
    late FakeActivitiesRepository repo;
    late ProviderContainer c;

    setUp(() {
      repo = FakeActivitiesRepository(clock: () => _now);
      c = ProviderContainer(overrides: _overrides(repo));
      addTearDown(c.dispose);
      c.listen(activityFormProvider, (_, _) {});
    });

    ActivityFormController form() => c.read(activityFormProvider.notifier);

    test('create validates first and hosts as the signed-in user', () async {
      expect(await form().submit(_draft(title: 'ab')), isNull);
      expect(
        c.read(activityFormProvider).error,
        ActivityFailureType.invalidTitle,
      );
      final id = await form().submit(_draft(location: const GeoPoint(5, 6)));
      expect(id, isNotNull);
      final created = await repo.fetchActivity(id!);
      expect(created.isMine, isTrue);
      expect(created.location, const GeoPoint(5, 6));
      expect(created.endsAt, _now.add(const Duration(hours: 4)));
    });

    test("users cannot edit or cancel someone else's activity", () async {
      repo.add(_activity('theirs'), hostId: 'host-2');
      expect(
        await form().submit(_draft(title: 'Taken over'), editingId: 'theirs'),
        isNull,
      );
      expect(c.read(activityFormProvider).error, ActivityFailureType.notHost);
      await expectLater(
        form().cancel('theirs'),
        throwsA(
          isA<ActivityFailure>().having(
            (f) => f.type,
            'type',
            ActivityFailureType.notHost,
          ),
        ),
      );
      expect((await repo.fetchActivity('theirs')).title, 'Activity theirs');
    });

    test('hosts can edit and cancel their own activity', () async {
      repo.add(_activity('mine'), hostId: 'user-1');
      expect(
        await form().submit(_draft(title: 'Renamed'), editingId: 'mine'),
        'mine',
      );
      expect((await repo.fetchActivity('mine')).title, 'Renamed');
      await form().cancel('mine');
      expect((await repo.fetchActivity('mine')).phase, ActivityPhase.cancelled);
      expect(
        await form().submit(_draft(title: 'Back on'), editingId: 'mine'),
        isNull,
      );
      expect(c.read(activityFormProvider).error, ActivityFailureType.cancelled);
    });

    test('server failures are shown', () async {
      repo.writeFailure = const ActivityFailure(ActivityFailureType.network);
      expect(await form().submit(_draft()), isNull);
      expect(c.read(activityFormProvider).error, ActivityFailureType.network);
    });
  });

  group('around you screen', () {
    testWidgets('shows markers and nearby cards, preview, then details', (
      tester,
    ) async {
      final repo = FakeActivitiesRepository(clock: () => _now)
        ..add(_activity('a', title: 'Study group', placeName: 'Main library'))
        ..add(
          _activity(
            'b',
            title: 'Coffee',
            location: const GeoPoint(-1.29, 36.82),
            startIn: Duration.zero,
          ),
        );
      await _openAroundYou(tester, repo);

      expect(find.byKey(const Key('activity-marker-a')), findsOneWidget);
      expect(find.byKey(const Key('activity-marker-b')), findsOneWidget);
      expect(find.byKey(const Key('activity-card-a')), findsOneWidget);
      expect(find.text('Live now'), findsOneWidget);

      await tester.tap(find.byKey(const Key('activity-marker-a')));
      await tester.pumpAndSettle();
      final preview = find.byKey(const Key('activity-preview-a'));
      expect(preview, findsOneWidget);
      expect(
        find.descendant(of: preview, matching: find.text('Hosted by Dana')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: preview, matching: find.text('Main library')),
        findsOneWidget,
      );

      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();
      expect(find.text('Activity'), findsOneWidget);
      expect(find.text('Study group'), findsOneWidget);
      expect(find.byKey(const Key('edit-activity')), findsNothing);
      expect(find.byKey(const Key('cancel-activity')), findsNothing);
    });

    testWidgets('empty and error states', (tester) async {
      final repo = FakeActivitiesRepository(clock: () => _now)
        ..fetchFailure = const ActivityFailure(ActivityFailureType.network);
      await _openAroundYou(tester, repo);
      expect(find.byKey(const Key('activities-error')), findsOneWidget);

      repo.fetchFailure = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activities-empty')), findsOneWidget);
      expect(find.byKey(const Key('nearby-activities')), findsNothing);
    });

    testWidgets('new activities appear live without refreshing', (
      tester,
    ) async {
      final repo = FakeActivitiesRepository(clock: () => _now);
      await _openAroundYou(tester, repo);
      expect(find.byKey(const Key('activity-marker-live')), findsNothing);

      repo.add(_activity('live'));
      repo.emit(const ActivityChanged('live'));
      await tester.pump(_settle);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activity-marker-live')), findsOneWidget);
    });

    testWidgets('denied location keeps the map usable', (tester) async {
      final repo = FakeActivitiesRepository(clock: () => _now)
        ..add(_activity('a'));
      final location = FakeLocationService(
        failure: const LocationFailure(LocationFailureType.denied),
      );
      await _openAroundYou(tester, repo, location: location);
      await tester.tap(find.byKey(const Key('locate-me')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('You can still browse the map'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('user-location')), findsNothing);
      expect(find.byKey(const Key('activity-marker-a')), findsOneWidget);
    });

    testWidgets('shared location shows the user dot', (tester) async {
      final repo = FakeActivitiesRepository(clock: () => _now);
      final location = FakeLocationService(location: _nairobi);
      await _openAroundYou(tester, repo, location: location);
      expect(find.byKey(const Key('user-location')), findsNothing);
      await tester.tap(find.byKey(const Key('locate-me')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('user-location')), findsOneWidget);
    });

    testWidgets('create an activity at a location picked on the map', (
      tester,
    ) async {
      final repo = FakeActivitiesRepository(clock: () => _now);
      await _openAroundYou(tester, repo);
      await tester.tap(find.byKey(const Key('create-activity')));
      await tester.pumpAndSettle();
      expect(find.text('New activity'), findsWidgets);

      await tester.tap(find.byKey(const Key('save-activity')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('activity-form-error')), findsOneWidget);

      final before = tester
          .widget<Text>(find.byKey(const Key('activity-location-text')))
          .data;
      final picker = find.byKey(const Key('activity-location-picker'));
      await tester.tapAt(tester.getCenter(picker) + const Offset(60, 40));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      final after = tester
          .widget<Text>(find.byKey(const Key('activity-location-text')))
          .data;
      expect(after, isNot(before), reason: 'tapping the map moves the pin');

      await tester.enterText(
        find.byKey(const Key('activity-title')),
        'Board games',
      );
      await tester.tap(find.byKey(const Key('save-activity')));
      await tester.pumpAndSettle();
      await tester.pump(_settle);
      await tester.pumpAndSettle();

      final created = await repo.fetchActivity('new-1');
      expect(created.title, 'Board games');
      expect(created.location, isNot(_nairobi));
      expect(find.byKey(const Key('activity-marker-new-1')), findsOneWidget);
    });

    testWidgets('hosts can cancel from the details screen', (tester) async {
      final repo = FakeActivitiesRepository(clock: () => _now)
        ..add(_activity('mine', title: 'My meetup'), hostId: 'user-1');
      await _openAroundYou(tester, repo);
      await tester.tap(find.byKey(const Key('activity-card-mine')));
      await tester.pumpAndSettle();
      expect(find.text('Hosted by you'), findsOneWidget);
      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit-activity')), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancel-activity')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-cancel-activity')));
      await tester.pumpAndSettle();
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.byKey(const Key('cancel-activity')), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pump(_settle);
      expect(find.byKey(const Key('activity-marker-mine')), findsNothing);
    });

    testWidgets('hosts can edit their activity', (tester) async {
      final repo = FakeActivitiesRepository(clock: () => _now)
        ..add(_activity('mine', title: 'My meetup'), hostId: 'user-1');
      await _openAroundYou(tester, repo);
      await tester.tap(find.byKey(const Key('activity-marker-mine')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('edit-activity')));
      await tester.pumpAndSettle();
      expect(find.text('Edit activity'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('activity-title')),
        'Renamed meetup',
      );
      await tester.tap(find.byKey(const Key('save-activity')));
      await tester.pumpAndSettle();
      expect(find.text('Renamed meetup'), findsOneWidget);
    });
  });

  test('signals type', () {
    const ActivitySignal s = ActivitiesResync();
    expect(s, isA<ActivitiesResync>());
  });
}
