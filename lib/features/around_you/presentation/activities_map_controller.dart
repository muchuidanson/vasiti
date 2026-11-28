import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/activities_providers.dart';
import '../domain/activities_repository.dart';
import '../domain/activity.dart';
import '../domain/activity_failure.dart';
import '../domain/location_service.dart';

class ActivitiesMapState {
  const ActivitiesMapState({
    this.activities = const [],
    this.hasLoaded = false,
    this.isLoading = false,
    this.failure,
    this.userLocation,
  });

  /// Upcoming and live activities in the visible area, nearest first.
  final List<Activity> activities;
  final bool hasLoaded;
  final bool isLoading;
  final ActivityFailure? failure;

  /// Shown on the map only; never sent anywhere except as the sort centre.
  final GeoPoint? userLocation;

  bool get isEmpty => hasLoaded && failure == null && activities.isEmpty;

  ActivitiesMapState copyWith({
    List<Activity>? activities,
    bool? hasLoaded,
    bool? isLoading,
    ActivityFailure? Function()? failure,
    GeoPoint? userLocation,
  }) => ActivitiesMapState(
    activities: activities ?? this.activities,
    hasLoaded: hasLoaded ?? this.hasLoaded,
    isLoading: isLoading ?? this.isLoading,
    failure: failure != null ? failure() : this.failure,
    userLocation: userLocation ?? this.userLocation,
  );
}

/// Loads activities for the visible map area and keeps them live.
///
/// Viewport changes and live signals are debounced into one reload, so a burst
/// of duplicate events or a quick pan costs a single query. A reconnect
/// triggers a reload in case events were missed. Activities that end while on
/// screen are dropped by a periodic local check.
class ActivitiesMapController extends Notifier<ActivitiesMapState> {
  static const debounce = Duration(milliseconds: 400);
  static const expiryCheckInterval = Duration(minutes: 1);

  GeoBounds? _bounds;
  GeoPoint? _center;
  Timer? _debounceTimer;
  int _generation = 0;

  @override
  ActivitiesMapState build() {
    ref.watch(authStateProvider.select((auth) => auth.value?.id));
    final repository = ref.watch(activitiesRepositoryProvider);
    final subscription = repository.signals().listen(_onSignal);
    ref.listen(activitiesChangedProvider, (_, _) => load());
    final expiry = Timer.periodic(expiryCheckInterval, (_) => _dropEnded());
    ref.onDispose(() {
      subscription.cancel();
      expiry.cancel();
      _debounceTimer?.cancel();
    });
    if (_bounds != null) _scheduleLoad();
    return const ActivitiesMapState();
  }

  GeoBounds? get bounds => _bounds;

  /// Called whenever the visible map area changes.
  void setViewport(GeoBounds bounds, GeoPoint center) {
    if (bounds == _bounds && center == _center) return;
    _bounds = bounds;
    _center = center;
    _scheduleLoad();
  }

  void _onSignal(ActivitySignal signal) => _scheduleLoad();

  void _scheduleLoad() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, load);
  }

  /// Loads the current viewport now. Keeps the current markers on failure.
  Future<void> load() async {
    _debounceTimer?.cancel();
    final bounds = _bounds;
    if (bounds == null) return;
    final generation = ++_generation;
    state = state.copyWith(isLoading: true);
    try {
      final user = state.userLocation;
      final near = user != null && bounds.contains(user) ? user : _center;
      final found = await ref
          .read(activitiesRepositoryProvider)
          .fetchInBounds(bounds, near: near);
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(
        activities: _active(found),
        hasLoaded: true,
        isLoading: false,
        failure: () => null,
      );
    } on ActivityFailure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(isLoading: false, failure: () => failure);
    }
  }

  List<Activity> _active(List<Activity> activities) {
    final now = ref.read(clockProvider)();
    return [
      for (final a in activities)
        if (a.phaseAt(now) case ActivityPhase.upcoming || ActivityPhase.live) a,
    ];
  }

  void _dropEnded() {
    final kept = _active(state.activities);
    if (kept.length != state.activities.length) {
      state = state.copyWith(activities: kept);
    }
  }

  /// Reads the device position once. With [prompt] false it never asks for
  /// permission and returns null on any problem. Throws [LocationFailure]
  /// when prompting and the position is unavailable.
  Future<GeoPoint?> locate({required bool prompt}) async {
    GeoPoint? location;
    try {
      location = await ref
          .read(locationServiceProvider)
          .currentLocation(prompt: prompt);
    } on LocationFailure {
      if (!prompt) return null;
      rethrow;
    } catch (_) {
      if (!prompt) return null;
      throw const LocationFailure(LocationFailureType.unavailable);
    }
    if (location != null && ref.mounted) {
      state = state.copyWith(userLocation: location);
    }
    return location;
  }
}

final activitiesMapProvider =
    NotifierProvider.autoDispose<ActivitiesMapController, ActivitiesMapState>(
      ActivitiesMapController.new,
    );

/// Bumped after this device creates, edits or cancels an activity, so the map
/// reloads even before the live event arrives.
class ActivitiesChanged extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final activitiesChangedProvider = NotifierProvider<ActivitiesChanged, int>(
  ActivitiesChanged.new,
);

/// One activity for the details screen.
final activityProvider = FutureProvider.autoDispose.family<Activity, String>(
  (ref, id) => ref.watch(activitiesRepositoryProvider).fetchActivity(id),
);
