import 'activity.dart';

enum LocationFailureType { serviceDisabled, denied, deniedForever, unavailable }

class LocationFailure implements Exception {
  const LocationFailure(this.type);

  final LocationFailureType type;

  @override
  String toString() => 'LocationFailure($type)';
}

/// One-off reads of the device position. Never streams or uploads it.
abstract interface class LocationService {
  /// The current position. With [prompt] false, returns null instead of asking
  /// for permission. Throws [LocationFailure] when the position is unavailable.
  Future<GeoPoint?> currentLocation({required bool prompt});
}
