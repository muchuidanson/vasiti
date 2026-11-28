import '../domain/auth_failure.dart';

String authFailureMessage(AuthFailure failure) => switch (failure.type) {
  AuthFailureType.invalidEmail => 'Enter a valid email address.',
  AuthFailureType.invalidOrExpiredOtp =>
    'That code is invalid or has expired. Check it or request a new code.',
  AuthFailureType.rateLimited =>
    'Too many attempts. Please wait a minute and try again.',
  AuthFailureType.network =>
    "Can't reach the server. Check your connection and try again.",
  AuthFailureType.signInDisabled =>
    'Email sign-in is currently unavailable. Please try again later.',
  AuthFailureType.emailDeliveryUnavailable => "We couldn't send a code to this address right now. Please try again later.",
  AuthFailureType.notConfigured =>
    "Sign-in is unavailable because the app isn't connected to a backend.",
  AuthFailureType.unknown => 'Something went wrong. Please try again.',
};
