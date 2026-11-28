import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/profile_repository_provider.dart';
import '../domain/profile.dart';

final myProfileProvider = FutureProvider.autoDispose<Profile?>((ref) async {
  final user = ref.watch(authStateProvider).value;
  final repository = ref.watch(profileRepositoryProvider);
  if (user == null || repository == null) return null;
  return repository.fetchProfile(user.id);
});
