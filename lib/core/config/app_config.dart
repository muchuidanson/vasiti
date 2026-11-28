import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Compile-time configuration supplied via `--dart-define` or
/// `--dart-define-from-file=.env`.
///
/// Only the Supabase project URL and the public publishable (anon) key belong
/// here. The service-role key must never be shipped in the Flutter app.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    this.mapTileUrl = defaultMapTileUrl,
  });

  const AppConfig.fromEnvironment()
    : supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey = const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      mapTileUrl = const String.fromEnvironment(
        'MAP_TILE_URL',
        defaultValue: defaultMapTileUrl,
      );

  /// OpenStreetMap's community tile server: free and keyless, but only for
  /// light use. Point MAP_TILE_URL at a hosted provider before launch.
  static const defaultMapTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  final String supabaseUrl;
  final String supabasePublishableKey;

  /// Raster tile URL template for the Around You map. Empty hides tiles.
  final String mapTileUrl;

  bool get usesOpenStreetMapTiles => mapTileUrl.contains('openstreetmap.org');

  bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => const AppConfig.fromEnvironment(),
);
