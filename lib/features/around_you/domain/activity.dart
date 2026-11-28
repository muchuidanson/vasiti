/// A point on the map. Only activity coordinates (and, transiently on the
/// device, the user's own position) are ever represented with this.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}

/// The visible map area. [west] > [east] means it crosses the antimeridian.
class GeoBounds {
  const GeoBounds({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  final double south;
  final double west;
  final double north;
  final double east;

  bool contains(GeoPoint p) {
    if (p.latitude < south || p.latitude > north) return false;
    return west <= east
        ? p.longitude >= west && p.longitude <= east
        : p.longitude >= west || p.longitude <= east;
  }

  @override
  bool operator ==(Object other) =>
      other is GeoBounds &&
      other.south == south &&
      other.west == west &&
      other.north == north &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, west, north, east);
}

enum ActivityCategory { social, study, sports, food, music, other }

enum ActivityPhase { upcoming, live, ended, cancelled }

class Activity {
  const Activity({
    required this.id,
    required this.title,
    required this.location,
    required this.startsAt,
    required this.endsAt,
    required this.phase,
    this.description,
    this.category = ActivityCategory.other,
    this.placeName,
    this.hostDisplayName,
    this.isMine = false,
    this.distanceMeters,
  });

  final String id;
  final String title;
  final String? description;
  final ActivityCategory category;
  final String? placeName;
  final GeoPoint location;
  final DateTime startsAt;
  final DateTime endsAt;

  /// Phase computed by the server when the activity was loaded.
  final ActivityPhase phase;

  /// Host's profile display name. Never the host's id or email.
  final String? hostDisplayName;
  final bool isMine;
  final double? distanceMeters;

  bool get isCancelled => phase == ActivityPhase.cancelled;

  /// Phase at [now], so activities that start or end while on screen update
  /// without another server round trip.
  ActivityPhase phaseAt(DateTime now) {
    if (isCancelled) return ActivityPhase.cancelled;
    if (!now.isBefore(endsAt)) return ActivityPhase.ended;
    if (!now.isBefore(startsAt)) return ActivityPhase.live;
    return ActivityPhase.upcoming;
  }

  /// Whether the host may still edit or cancel it.
  bool canManageAt(DateTime now) {
    final p = phaseAt(now);
    return isMine && (p == ActivityPhase.upcoming || p == ActivityPhase.live);
  }
}
