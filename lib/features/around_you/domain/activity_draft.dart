import 'activity.dart';

/// What the user entered on the create or edit screen.
class ActivityDraft {
  const ActivityDraft({
    required this.title,
    required this.location,
    required this.startsAt,
    this.description = '',
    this.category = ActivityCategory.other,
    this.placeName = '',
    this.endsAt,
  });

  final String title;
  final String description;
  final ActivityCategory category;
  final String placeName;
  final GeoPoint? location;
  final DateTime? startsAt;

  /// Optional. The server uses [ActivityRules.defaultDuration] when null.
  final DateTime? endsAt;
}
