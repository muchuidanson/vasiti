import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/auth_repository.dart';
import 'supabase_auth_repository.dart';
import 'unconfigured_auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) {
    return const UnconfiguredAuthRepository();
  }
  return SupabaseAuthRepository(Supabase.instance.client.auth);
});
