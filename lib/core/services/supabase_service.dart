import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

abstract final class SupabaseService {
  /// Initializes Supabase only when credentials are provided, so the app
  /// stays runnable without a backend.
  static Future<bool> initializeIfConfigured(AppConfig config) async {
    if (!config.isSupabaseConfigured) return false;
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
    );
    return true;
  }
}
