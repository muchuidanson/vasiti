import '../domain/activities_repository.dart';
import '../domain/activity.dart';
import '../domain/activity_draft.dart';
import '../domain/activity_failure.dart';

/// Used when Supabase is not configured: every call fails clearly.
class UnconfiguredActivitiesRepository implements ActivitiesRepository {
  const UnconfiguredActivitiesRepository();

  static const _failure = ActivityFailure(ActivityFailureType.notConfigured);

  @override
  Future<List<Activity>> fetchInBounds(
    GeoBounds bounds, {
    GeoPoint? near,
    int limit = 100,
  }) => Future.error(_failure);

  @override
  Future<Activity> fetchActivity(String id) => Future.error(_failure);

  @override
  Future<String> createActivity(ActivityDraft draft) => Future.error(_failure);

  @override
  Future<void> updateActivity(String id, ActivityDraft draft) =>
      Future.error(_failure);

  @override
  Future<void> cancelActivity(String id) => Future.error(_failure);

  @override
  Stream<ActivitySignal> signals() => const Stream.empty();
}
