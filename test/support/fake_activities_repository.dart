import 'dart:async';

import 'package:vasiti/features/around_you/domain/activities_repository.dart';
import 'package:vasiti/features/around_you/domain/activity.dart';
import 'package:vasiti/features/around_you/domain/activity_draft.dart';
import 'package:vasiti/features/around_you/domain/activity_failure.dart';
import 'package:vasiti/features/around_you/domain/location_service.dart';

/// Stored row: the host id stays here and never reaches [Activity].
class _Row {
  _Row(this.activity, this.hostId, this.hostName);

  Activity activity;
  final String hostId;
  final String? hostName;
}

/// In-memory stand-in that applies the same ownership rules as the database.
class FakeActivitiesRepository implements ActivitiesRepository {
  FakeActivitiesRepository({this.userId = 'user-1', DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  String userId;
  DateTime Function() clock;
  final _rows = <_Row>[];
  final _signals = StreamController<ActivitySignal>.broadcast();
  int fetchCount = 0;
  GeoPoint? lastNear;
  ActivityFailure? fetchFailure;
  ActivityFailure? writeFailure;
  int _nextId = 1;

  bool get hasListener => _signals.hasListener;

  void add(Activity activity, {String hostId = 'host-2', String? hostName}) =>
      _rows.add(_Row(activity, hostId, hostName ?? activity.hostDisplayName));

  /// Simulates a Realtime event.
  void emit(ActivitySignal signal) => _signals.add(signal);

  Activity _view(_Row r) {
    final a = r.activity;
    return Activity(
      id: a.id,
      title: a.title,
      description: a.description,
      category: a.category,
      placeName: a.placeName,
      location: a.location,
      startsAt: a.startsAt,
      endsAt: a.endsAt,
      phase: a.isCancelled ? ActivityPhase.cancelled : a.phaseAt(clock()),
      hostDisplayName: r.hostName,
      isMine: r.hostId == userId,
      distanceMeters: a.distanceMeters,
    );
  }

  _Row _owned(String id) {
    final row = _rows.where((r) => r.activity.id == id).firstOrNull;
    if (row == null) throw const ActivityFailure(ActivityFailureType.notFound);
    if (row.hostId != userId) {
      throw const ActivityFailure(ActivityFailureType.notHost);
    }
    if (row.activity.isCancelled) {
      throw const ActivityFailure(ActivityFailureType.cancelled);
    }
    if (!clock().isBefore(row.activity.endsAt)) {
      throw const ActivityFailure(ActivityFailureType.ended);
    }
    return row;
  }

  Activity _fromDraft(String id, ActivityDraft d) => Activity(
    id: id,
    title: d.title.trim(),
    description: d.description.trim().isEmpty ? null : d.description.trim(),
    category: d.category,
    placeName: d.placeName.trim().isEmpty ? null : d.placeName.trim(),
    location: d.location!,
    startsAt: d.startsAt!,
    endsAt: d.endsAt ?? d.startsAt!.add(const Duration(hours: 3)),
    phase: ActivityPhase.upcoming,
  );

  @override
  Future<List<Activity>> fetchInBounds(
    GeoBounds bounds, {
    GeoPoint? near,
    int limit = 100,
  }) async {
    fetchCount++;
    lastNear = near;
    if (fetchFailure case final f?) throw f;
    final now = clock();
    return [
      for (final r in _rows)
        if (!r.activity.isCancelled &&
            now.isBefore(r.activity.endsAt) &&
            bounds.contains(r.activity.location))
          _view(r),
    ].take(limit).toList();
  }

  @override
  Future<Activity> fetchActivity(String id) async {
    if (fetchFailure case final f?) throw f;
    final row = _rows.where((r) => r.activity.id == id).firstOrNull;
    if (row == null) throw const ActivityFailure(ActivityFailureType.notFound);
    return _view(row);
  }

  @override
  Future<String> createActivity(ActivityDraft draft) async {
    if (writeFailure case final f?) throw f;
    final id = 'new-${_nextId++}';
    _rows.add(_Row(_fromDraft(id, draft), userId, 'Me'));
    return id;
  }

  @override
  Future<void> updateActivity(String id, ActivityDraft draft) async {
    if (writeFailure case final f?) throw f;
    _owned(id).activity = _fromDraft(id, draft);
  }

  @override
  Future<void> cancelActivity(String id) async {
    if (writeFailure case final f?) throw f;
    final row = _owned(id);
    final a = row.activity;
    row.activity = Activity(
      id: a.id,
      title: a.title,
      description: a.description,
      category: a.category,
      placeName: a.placeName,
      location: a.location,
      startsAt: a.startsAt,
      endsAt: a.endsAt,
      phase: ActivityPhase.cancelled,
    );
  }

  @override
  Stream<ActivitySignal> signals() => _signals.stream;
}

class FakeLocationService implements LocationService {
  FakeLocationService({this.location, this.failure, this.granted = false});

  GeoPoint? location;
  LocationFailure? failure;

  /// Whether permission was already granted (no prompt needed).
  bool granted;
  int promptCount = 0;

  @override
  Future<GeoPoint?> currentLocation({required bool prompt}) async {
    if (!granted && !prompt) return null;
    if (prompt) promptCount++;
    if (failure case final f?) throw f;
    return location;
  }
}
