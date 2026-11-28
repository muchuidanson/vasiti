enum AuthFailureType {
  invalidEmail,

  /// Supabase does not distinguish a wrong code from an expired one.
  invalidOrExpiredOtp,
  rateLimited,
  network,
  signInDisabled,
  emailDeliveryUnavailable,
  notConfigured,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.type, {this.debugMessage});

  final AuthFailureType type;
  final String? debugMessage;

  @override
  String toString() => 'AuthFailure($type, $debugMessage)';
}
