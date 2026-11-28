import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/activities_repository.dart';
import '../domain/activity.dart';
import '../domain/activity_draft.dart';
import '../domain/activity_failure.dart';

class SupabaseActivitiesRepository implements ActivitiesRepository {
  SupabaseActivitiesRepository(this._client);

  final SupabaseClient _client;

  /// Private Realtime topic the activities trigger broadcasts on.
  static const topic = 'activities';
  static const changedEvent = 'activity_changed';
  static const defaultLimit = 100;

  @override
  Future<List<Activity>> fetchInBounds(
    GeoBounds bounds, {
    GeoPoint? near,
    int limit = defaultLimit,
  }) => guardActivityCall(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_activities_in_bounds',
      params: {
        'p_min_lat': bounds.south,
        'p_min_lng': bounds.west,
        'p_max_lat': bounds.north,
        'p_max_lng': bounds.east,
        'p_center_lat': near?.latitude,
        'p_center_lng': near?.longitude,
        'p_limit': limit,
      },
    );
    return [
      for (final row in rows) activityFromRow(row as Map<String, dynamic>),
    ];
  });

  @override
  Future<Activity> fetchActivity(String id) => guardActivityCall(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'get_activity',
      params: {'p_activity_id': id},
    );
    if (rows.isEmpty) throw const ActivityFailure(ActivityFailureType.notFound);
    return activityFromRow(rows.first as Map<String, dynamic>);
  });

  @override
  Future<String> createActivity(ActivityDraft draft) =>
      guardActivityCall(() async {
        final id = await _client.rpc<String>(
          'create_activity',
          params: draftParams(draft),
        );
        return id;
      });

  @override
  Future<void> updateActivity(String id, ActivityDraft draft) =>
      guardActivityCall(
        () => _client.rpc<void>(
          'update_activity',
          params: {'p_activity_id': id, ...draftParams(draft)},
        ),
      );

  @override
  Future<void> cancelActivity(String id) => guardActivityCall(
    () => _client.rpc<void>('cancel_activity', params: {'p_activity_id': id}),
  );

  @override
  Stream<ActivitySignal> signals() {
    late final StreamController<ActivitySignal> controller;
    RealtimeChannel? channel;
    controller = StreamController<ActivitySignal>(
      onListen: () {
        channel = _client
            .channel(topic, opts: const RealtimeChannelConfig(private: true))
            .onBroadcast(
              event: changedEvent,
              callback: (message) {
                final id = activityIdFromBroadcast(message);
                if (id != null) controller.add(ActivityChanged(id));
              },
            )
            .subscribe((status, error) {
              if (status == RealtimeSubscribeStatus.subscribed) {
                controller.add(const ActivitiesResync());
              }
            });
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return controller.stream;
  }
}

/// Database broadcasts arrive either as the bare payload or wrapped in
/// `{payload: {...}}` depending on the client version.
String? activityIdFromBroadcast(Map<String, dynamic> message) {
  final inner = message['payload'];
  final data = inner is Map ? inner : message;
  final id = data['id'];
  return id is String ? id : null;
}

Map<String, dynamic> draftParams(ActivityDraft draft) => {
  'p_title': draft.title.trim(),
  'p_description': draft.description.trim(),
  'p_category': draft.category.name,
  'p_place_name': draft.placeName.trim(),
  'p_latitude': draft.location?.latitude,
  'p_longitude': draft.location?.longitude,
  'p_starts_at': draft.startsAt?.toUtc().toIso8601String(),
  'p_ends_at': draft.endsAt?.toUtc().toIso8601String(),
};

Activity activityFromRow(Map<String, dynamic> row) {
  final phase = ActivityPhase.values.asNameMap()[row['phase']];
  return Activity(
    id: row['id'] as String,
    title: row['title'] as String,
    description: row['description'] as String?,
    category:
        ActivityCategory.values.asNameMap()[row['category']] ??
        ActivityCategory.other,
    placeName: row['place_name'] as String?,
    location: GeoPoint(
      (row['latitude'] as num).toDouble(),
      (row['longitude'] as num).toDouble(),
    ),
    startsAt: DateTime.parse(row['starts_at'] as String),
    endsAt: DateTime.parse(row['ends_at'] as String),
    phase: phase ?? ActivityPhase.upcoming,
    hostDisplayName: row['host_display_name'] as String?,
    isMine: row['is_mine'] as bool? ?? false,
    distanceMeters: (row['distance_m'] as num?)?.toDouble(),
  );
}

/// Converts Supabase and network errors into [ActivityFailure]s.
Future<T> guardActivityCall<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on ActivityFailure {
    rethrow;
  } on PostgrestException catch (e) {
    throw mapActivityException(e);
  } on AuthException catch (e) {
    throw ActivityFailure(
      ActivityFailureType.notAuthenticated,
      debugMessage: e.message,
    );
  } catch (e) {
    final text = '$e';
    final network =
        text.contains('SocketException') ||
        text.contains('ClientException') ||
        text.contains('Failed host lookup') ||
        text.contains('XMLHttpRequest');
    throw ActivityFailure(
      network ? ActivityFailureType.network : ActivityFailureType.unknown,
      debugMessage: text,
    );
  }
}

/// Maps the stable messages raised by the activity functions.
ActivityFailure mapActivityException(PostgrestException e) {
  final type = switch (e.message) {
    'invalid_title' => ActivityFailureType.invalidTitle,
    'description_too_long' => ActivityFailureType.descriptionTooLong,
    'place_name_too_long' => ActivityFailureType.placeNameTooLong,
    'invalid_category' => ActivityFailureType.invalidCategory,
    'invalid_coordinates' => ActivityFailureType.invalidCoordinates,
    'invalid_start_time' => ActivityFailureType.invalidStartTime,
    'invalid_end_time' => ActivityFailureType.invalidEndTime,
    'activity_not_found' => ActivityFailureType.notFound,
    'not_activity_host' => ActivityFailureType.notHost,
    'activity_cancelled' => ActivityFailureType.cancelled,
    'activity_ended' => ActivityFailureType.ended,
    'not_authenticated' => ActivityFailureType.notAuthenticated,
    _ when e.code == '42501' => ActivityFailureType.notAuthenticated,
    _ => ActivityFailureType.unknown,
  };
  return ActivityFailure(type, debugMessage: '${e.code}: ${e.message}');
}
