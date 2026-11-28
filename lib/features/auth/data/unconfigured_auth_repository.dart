import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

/// Used when no Supabase credentials are configured: always signed out, and
/// sign-in attempts fail with [AuthFailureType.notConfigured].
class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  static const _failure = AuthFailure(AuthFailureType.notConfigured);

  @override
  Stream<AuthUser?> authStateChanges() => Stream.value(null);

  @override
  Future<void> requestEmailOtp(String email) => Future.error(_failure);

  @override
  Future<void> verifyEmailOtp({required String email, required String token}) =>
      Future.error(_failure);

  @override
  Future<void> signOut() async {}
}
