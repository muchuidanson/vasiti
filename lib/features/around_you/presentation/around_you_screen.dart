import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/constants/app_constants.dart';
import '../data/activities_providers.dart';
import '../domain/activity.dart';
import '../domain/location_service.dart';
import 'activities_map_controller.dart';
import 'activity_failure_message.dart';
import 'activity_map.dart';
import 'activity_preview.dart';

/// Map of upcoming and live activities, with a strip of the nearest ones.
/// Activities are mapped, never students: the user's own position is shown
/// only after they share it and is never uploaded.
class AroundYouScreen extends ConsumerStatefulWidget {
  const AroundYouScreen({super.key});

  @override
  ConsumerState<AroundYouScreen> createState() => _AroundYouScreenState();
}

class _AroundYouScreenState extends ConsumerState<AroundYouScreen> {
  final _map = MapController();
  bool _ready = false;
  String? _selectedId;

  ActivitiesMapController get _controller =>
      ref.read(activitiesMapProvider.notifier);

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _reportViewport(MapCamera camera) => _controller.setViewport(
    boundsFromCamera(camera),
    toGeoPoint(camera.center),
  );

  Future<void> _onMapReady() async {
    _ready = true;
    _reportViewport(_map.camera);
    // Only centre on the user if they already granted permission; never ask
    // on open.
    final here = await _controller.locate(prompt: false);
    if (here != null && mounted) {
      _moveTo(here, AppConstants.defaultMapZoom + 1);
    }
  }

  void _moveTo(GeoPoint point, [double? zoom]) {
    if (!_ready) return;
    _map.move(toLatLng(point), zoom ?? _map.camera.zoom);
  }

  Future<void> _locateMe() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final here = await _controller.locate(prompt: true);
      if (here != null && mounted) {
        _moveTo(here, AppConstants.defaultMapZoom + 1);
      }
    } on LocationFailure catch (failure) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(locationFailureMessage(failure.type))),
        );
    }
  }

  Future<void> _showPreview(Activity activity) async {
    setState(() => _selectedId = activity.id);
    final openDetails = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ActivityPreview(
        activity: activity,
        onOpenDetails: () => Navigator.of(sheetContext).pop(true),
      ),
    );
    if (!mounted) return;
    setState(() => _selectedId = null);
    if (openDetails == true) {
      await context.pushNamed(
        AppRoutes.activityDetails,
        pathParameters: {'activityId': activity.id},
      );
    }
  }

  void _create() {
    final center = _ready
        ? toGeoPoint(_map.camera.center)
        : const GeoPoint(
            AppConstants.defaultMapLatitude,
            AppConstants.defaultMapLongitude,
          );
    context.pushNamed(
      AppRoutes.createActivity,
      queryParameters: {
        'lat': center.latitude.toString(),
        'lng': center.longitude.toString(),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activitiesMapProvider);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Around You'),
        actions: [
          IconButton(
            key: const Key('locate-me'),
            tooltip: 'Show my location',
            icon: const Icon(Icons.my_location),
            onPressed: _locateMe,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('create-activity'),
        heroTag: 'create-activity',
        onPressed: _create,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('New activity'),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: const LatLng(
                      AppConstants.defaultMapLatitude,
                      AppConstants.defaultMapLongitude,
                    ),
                    initialZoom: AppConstants.defaultMapZoom,
                    minZoom: 3,
                    maxZoom: 18,
                    onMapReady: _onMapReady,
                    onPositionChanged: (camera, _) {
                      if (_ready) _reportViewport(camera);
                    },
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    const ActivityMapTiles(),
                    MarkerLayer(
                      markers: [
                        if (state.userLocation case final here?)
                          Marker(
                            point: toLatLng(here),
                            width: 20,
                            height: 20,
                            child: const UserLocationDot(),
                          ),
                        for (final a in state.activities)
                          Marker(
                            key: Key('activity-marker-${a.id}'),
                            point: toLatLng(a.location),
                            width: 36,
                            height: 36,
                            child: GestureDetector(
                              onTap: () => _showPreview(a),
                              child: Semantics(
                                button: true,
                                label: a.title,
                                child: ActivityMarkerIcon(
                                  category: a.category,
                                  live: a.phaseAt(now) == ActivityPhase.live,
                                  selected: a.id == _selectedId,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (state.isLoading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      key: Key('activities-loading'),
                    ),
                  ),
                if (state.failure != null || state.isEmpty)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: _StatusCard(state: state, onRetry: _controller.load),
                  ),
              ],
            ),
          ),
          if (state.activities.isNotEmpty)
            SizedBox(
              height: 132,
              child: ListView.separated(
                key: const Key('nearby-activities'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                itemCount: state.activities.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final a = state.activities[i];
                  return ActivityCard(
                    activity: a,
                    onTap: () {
                      _moveTo(a.location);
                      _showPreview(a);
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.onRetry});

  final ActivitiesMapState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failure = state.failure;
    return Card(
      key: Key(failure != null ? 'activities-error' : 'activities-empty'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(failure != null ? Icons.cloud_off : Icons.explore_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                failure != null ? activityFailureMessage(failure.type) : 'Nothing happening here yet. Move the map or start an activity.',
              ),
            ),
            if (failure != null)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
