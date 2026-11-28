import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

enum AuthOperation { requestOtp, verifyOtp, signOut }

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth);

  final GoTrueClient _auth;

  @override
  Stream<AuthUser?> authStateChanges() async* {
    yield _toAuthUser(_auth.currentUser);
    yield* _auth.onAuthStateChange.map(
      (state) => _toAuthUser(state.session?.user),
    );
  }

  @override
  Future<void> requestEmailOtp(String email) => _guard(
    AuthOperation.requestOtp,
    () => _auth.signInWithOtp(email: email, shouldCreateUser: true),
  );

  @override
  Future<void> verifyEmailOtp({required String email, required String token}) =>
      _guard(AuthOperation.verifyOtp, () async {
        final response = await _auth.verifyOTP(
          type: OtpType.email,
          email: email,
          token: token,
        );
        if (response.session == null) {
          throw const AuthFailure(
            AuthFailureType.unknown,
            debugMessage: 'verifyOTP returned no session',
          );
        }
      });

  @override
  Future<void> signOut() => _guard(AuthOperation.signOut, _auth.signOut);

  static AuthUser? _toAuthUser(User? user) =>
      user == null ? null : AuthUser(id: user.id, email: user.email);

  static Future<void> _guard(
    AuthOperation operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw mapAuthException(e, operation);
    } catch (e) {
      throw AuthFailure(AuthFailureType.unknown, debugMessage: '$e');
    }
  }
}

AuthFailure mapAuthException(AuthException e, AuthOperation operation) {
  AuthFailure failure(AuthFailureType type) => AuthFailure(
    type,
    debugMessage: '${e.code ?? e.statusCode}: ${e.message}',
  );

  if (e is AuthRetryableFetchException) {
    return failure(AuthFailureType.network);
  }
  switch (e.code) {
    case 'otp_expired':
      return failure(AuthFailureType.invalidOrExpiredOtp);
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return failure(AuthFailureType.rateLimited);
    case 'email_address_invalid':
      return failure(AuthFailureType.invalidEmail);
    case 'validation_failed':
      return failure(
        operation == AuthOperation.verifyOtp
            ? AuthFailureType.invalidOrExpiredOtp
            : AuthFailureType.invalidEmail,
      );
    case 'signup_disabled':
    case 'email_provider_disabled':
    case 'otp_disabled':
      return failure(AuthFailureType.signInDisabled);
    case 'email_address_not_authorized':
      return failure(AuthFailureType.emailDeliveryUnavailable);
  }
  if (e.statusCode == '429') return failure(AuthFailureType.rateLimited);
  return failure(AuthFailureType.unknown);
}
