import 'auth_user.dart';

/// Email one-time-code authentication. Implementations throw `AuthFailure`.
abstract interface class AuthRepository {
  /// Emits the current user (or null) immediately, then on every change.
  Stream<AuthUser?> authStateChanges();

  /// Sends a one-time code to [email]. Creates the account if it is new.
  Future<void> requestEmailOtp(String email);

  /// Verifies [token] for [email] and starts a persisted session.
  Future<void> verifyEmailOtp({required String email, required String token});

  Future<void> signOut();
}
