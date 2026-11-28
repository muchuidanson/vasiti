import 'package:geolocator/geolocator.dart';

import '../domain/activity.dart';
import '../domain/location_service.dart';

/// Reads the position once, at low accuracy, only when asked.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<GeoPoint?> currentLocation({required bool prompt}) async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (!prompt) return null;
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
        if (!prompt) return null;
        throw const LocationFailure(LocationFailureType.denied);
      case LocationPermission.deniedForever:
        if (!prompt) return null;
        throw const LocationFailure(LocationFailureType.deniedForever);
      case LocationPermission.unableToDetermine:
        if (!prompt) return null;
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        break;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (!prompt) return null;
      throw const LocationFailure(LocationFailureType.serviceDisabled);
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on LocationServiceDisabledException {
      throw const LocationFailure(LocationFailureType.serviceDisabled);
    } on PermissionDeniedException {
      throw const LocationFailure(LocationFailureType.denied);
    } catch (_) {
      throw const LocationFailure(LocationFailureType.unavailable);
    }
  }
}
