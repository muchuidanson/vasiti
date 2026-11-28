import '../domain/activity_failure.dart';
import '../domain/activity_rules.dart';
import '../domain/location_service.dart';

String activityFailureMessage(ActivityFailureType type) => switch (type) {
  ActivityFailureType.invalidTitle =>
    'Give your activity a title of ${ActivityRules.minTitleLength}–'
        '${ActivityRules.maxTitleLength} characters.',
  ActivityFailureType.descriptionTooLong =>
    'Descriptions can be up to ${ActivityRules.maxDescriptionLength} characters.',
  ActivityFailureType.placeNameTooLong =>
    'Place names can be up to ${ActivityRules.maxPlaceNameLength} characters.',
  ActivityFailureType.invalidCategory => 'Pick a category from the list.',
  ActivityFailureType.invalidCoordinates =>
    'Tap the map to choose where the activity happens.',
  ActivityFailureType.invalidStartTime =>
    'Choose a start time from now up to a year ahead.',
  ActivityFailureType.invalidEndTime =>
    'The end time must be after the start, in the future, and within 7 days.',
  ActivityFailureType.notFound => 'This activity no longer exists.',
  ActivityFailureType.notHost => 'Only the host can change this activity.',
  ActivityFailureType.cancelled => 'This activity was cancelled.',
  ActivityFailureType.ended => 'This activity has already ended.',
  ActivityFailureType.network =>
    "Couldn't reach Vasiti. Check your connection and try again.",
  ActivityFailureType.notAuthenticated => 'Please sign in again.',
  ActivityFailureType.notConfigured => 'Vasiti is not connected to a server.',
  ActivityFailureType.unknown => 'Something went wrong. Please try again.',
};

String locationFailureMessage(LocationFailureType type) => switch (type) {
  LocationFailureType.serviceDisabled =>
    'Location is turned off. You can still browse the map.',
  LocationFailureType.denied =>
    'Location permission was denied. You can still browse the map.',
  LocationFailureType.deniedForever => 'Location is blocked for Vasiti. Allow it in settings, or keep browsing the map.',
  LocationFailureType.unavailable =>
    "Couldn't get your location. You can still browse the map.",
};
