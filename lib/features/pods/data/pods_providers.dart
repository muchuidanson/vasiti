import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/pods_repository.dart';
import 'supabase_pods_repository.dart';
import 'unconfigured_pods_repository.dart';

final podsRepositoryProvider = Provider<PodsRepository>((ref) {
  if (!ref.watch(appConfigProvider).isSupabaseConfigured) {
    return const UnconfiguredPodsRepository();
  }
  return SupabasePodsRepository(Supabase.instance.client);
});
