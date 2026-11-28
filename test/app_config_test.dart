import 'package:flutter_test/flutter_test.dart';
import 'package:vasiti/core/config/app_config.dart';

void main() {
  test('isSupabaseConfigured requires both URL and anon key', () {
    expect(
      const AppConfig(
        supabaseUrl: '',
        supabasePublishableKey: '',
      ).isSupabaseConfigured,
      isFalse,
    );
    expect(
      const AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: '',
      ).isSupabaseConfigured,
      isFalse,
    );
    expect(
      const AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'key',
      ).isSupabaseConfigured,
      isTrue,
    );
  });

  test('defaults to unconfigured when no dart-defines are passed', () {
    expect(const AppConfig.fromEnvironment().isSupabaseConfigured, isFalse);
  });
}
