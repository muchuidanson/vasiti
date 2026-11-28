import 'activity.dart';
import 'activity_draft.dart';

/// A hint from the live channel that activities changed.
sealed class ActivitySignal {
  const ActivitySignal();
}

/// One activity was created or updated (including cancelled).
class ActivityChanged extends ActivitySignal {
  const ActivityChanged(this.activityId);

  final String activityId;
}

/// The channel (re)connected; events may have been missed, so reload.
class ActivitiesResync extends ActivitySignal {
  const ActivitiesResync();
}

/// Backend access for activities. Implementations throw [ActivityFailure].
abstract interface class ActivitiesRepository {
  /// Upcoming and live activities inside [bounds], nearest to [near] first.
  Future<List<Activity>> fetchInBounds(
    GeoBounds bounds, {
    GeoPoint? near,
    int limit,
  });

  /// Any activity by id, including ended or cancelled ones.
  Future<Activity> fetchActivity(String id);

  /// Creates an activity hosted by the signed-in user and returns its id.
  Future<String> createActivity(ActivityDraft draft);

  Future<void> updateActivity(String id, ActivityDraft draft);

  Future<void> cancelActivity(String id);

  /// Live change hints. Listening opens one channel; cancelling closes it.
  Stream<ActivitySignal> signals();
}
