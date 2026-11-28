import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/activities_repository.dart';
import '../domain/location_service.dart';
import 'geolocator_location_service.dart';
import 'supabase_activities_repository.dart';
import 'unconfigured_activities_repository.dart';

final activitiesRepositoryProvider = Provider<ActivitiesRepository>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) {
    return const UnconfiguredActivitiesRepository();
  }
  return SupabaseActivitiesRepository(Supabase.instance.client);
});

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);

/// Clock used for activity lifecycle checks; overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
