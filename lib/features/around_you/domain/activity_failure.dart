enum ActivityFailureType {
  invalidTitle,
  descriptionTooLong,
  placeNameTooLong,
  invalidCategory,
  invalidCoordinates,
  invalidStartTime,
  invalidEndTime,
  notFound,
  notHost,
  cancelled,
  ended,
  network,
  notAuthenticated,
  notConfigured,
  unknown,
}

class ActivityFailure implements Exception {
  const ActivityFailure(this.type, {this.debugMessage});

  final ActivityFailureType type;
  final String? debugMessage;

  @override
  String toString() => 'ActivityFailure($type, $debugMessage)';
}
