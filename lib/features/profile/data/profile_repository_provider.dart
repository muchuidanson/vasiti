import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/profile_repository.dart';
import 'supabase_profile_repository.dart';

/// Null when Supabase is not configured.
final profileRepositoryProvider = Provider<ProfileRepository?>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) return null;
  return SupabaseProfileRepository(Supabase.instance.client);
});
