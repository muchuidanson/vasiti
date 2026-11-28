import 'activity_draft.dart';
import 'activity_failure.dart';

/// Client-side copy of the checks in create_activity()/update_activity().
/// The server enforces them again.
abstract final class ActivityRules {
  static const minTitleLength = 3;
  static const maxTitleLength = 80;
  static const maxDescriptionLength = 1000;
  static const maxPlaceNameLength = 120;
  static const defaultDuration = Duration(hours: 3);
  static const maxDuration = Duration(days: 7);
  static const maxLeadTime = Duration(days: 365);
  static const startGrace = Duration(hours: 1);

  /// Returns the first problem with [draft], or null if it is valid.
  /// [originalStart] is the saved start time when editing: an unchanged start
  /// may be in the past (the activity may already be live).
  static ActivityFailureType? validate(
    ActivityDraft draft,
    DateTime now, {
    DateTime? originalStart,
  }) {
    final title = draft.title.trim();
    if (title.length < minTitleLength || title.length > maxTitleLength) {
      return ActivityFailureType.invalidTitle;
    }
    if (draft.description.trim().length > maxDescriptionLength) {
      return ActivityFailureType.descriptionTooLong;
    }
    if (draft.placeName.trim().length > maxPlaceNameLength) {
      return ActivityFailureType.placeNameTooLong;
    }
    final location = draft.location;
    if (location == null || !location.isValid) {
      return ActivityFailureType.invalidCoordinates;
    }
    final start = draft.startsAt;
    if (start == null || start.isAfter(now.add(maxLeadTime))) {
      return ActivityFailureType.invalidStartTime;
    }
    final startChanged = originalStart == null || start != originalStart;
    if (startChanged && start.isBefore(now.subtract(startGrace))) {
      return ActivityFailureType.invalidStartTime;
    }
    final end = draft.endsAt ?? start.add(defaultDuration);
    if (!end.isAfter(start) ||
        end.isAfter(start.add(maxDuration)) ||
        !end.isAfter(now)) {
      return ActivityFailureType.invalidEndTime;
    }
    return null;
  }
}
