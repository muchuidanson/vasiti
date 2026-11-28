import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository_provider.dart';
import '../domain/auth_status.dart';
import '../domain/auth_user.dart';

final authStateProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);

final authStatusProvider = Provider<AuthStatus>((ref) {
  final auth = ref.watch(authStateProvider);
  if (auth.hasValue) {
    return auth.value == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
  }
  return auth.hasError ? AuthStatus.unauthenticated : AuthStatus.unknown;
});
