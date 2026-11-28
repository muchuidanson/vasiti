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
  });

  const AppConfig.fromEnvironment()
    : supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey = const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      );

  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => const AppConfig.fromEnvironment(),
);
