import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/activity.dart';
import 'activity_format.dart';

LatLng toLatLng(GeoPoint p) => LatLng(p.latitude, p.longitude);

GeoPoint toGeoPoint(LatLng p) => GeoPoint(p.latitude, p.longitude);

double _wrapLng(double lng) => ((lng + 180) % 360 + 360) % 360 - 180;

/// The camera's visible area as valid coordinates. Longitudes wrap, so a view
/// across the antimeridian gives west > east; a view wider than the world
/// covers every longitude.
GeoBounds boundsFromCamera(MapCamera camera) {
  final b = camera.visibleBounds;
  final south = b.south.clamp(-90.0, 90.0);
  final north = b.north.clamp(-90.0, 90.0);
  if (b.east - b.west >= 360) {
    return GeoBounds(south: south, west: -180, north: north, east: 180);
  }
  return GeoBounds(
    south: south,
    west: _wrapLng(b.west),
    north: north,
    east: _wrapLng(b.east),
  );
}

/// Base tile layer plus the attribution the tile provider requires.
/// Renders nothing when no tile URL is configured.
class ActivityMapTiles extends ConsumerWidget {
  const ActivityMapTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    if (config.mapTileUrl.isEmpty) return const SizedBox.shrink();
    return Stack(
      children: [
        TileLayer(
          urlTemplate: config.mapTileUrl,
          userAgentPackageName: AppConstants.packageId,
        ),
        RichAttributionWidget(
          attributions: [
            TextSourceAttribution(
              config.usesOpenStreetMapTiles
                  ? 'OpenStreetMap contributors'
                  : 'Map data providers',
            ),
          ],
        ),
      ],
    );
  }
}

class ActivityMarkerIcon extends StatelessWidget {
  const ActivityMarkerIcon({
    super.key,
    required this.category,
    this.live = false,
    this.selected = false,
  });

  final ActivityCategory category;
  final bool live;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: live ? scheme.primary : scheme.secondary,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? scheme.tertiary : scheme.surface,
          width: selected ? 3 : 2,
        ),
        boxShadow: const [BoxShadow(blurRadius: 3, color: Color(0x55000000))],
      ),
      child: Center(
        child: Icon(
          categoryIcon(category),
          size: 18,
          color: live ? scheme.onPrimary : scheme.onSecondary,
        ),
      ),
    );
  }
}

/// The user's own position (only after they shared it). Not interactive.
class UserLocationDot extends StatelessWidget {
  const UserLocationDot({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('user-location'),
      decoration: BoxDecoration(
        color: Colors.blue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Color(0x55000000))],
      ),
    );
  }
}
