const otpMinLength = 6;
const otpMaxLength = 10;

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _digitsOnly = RegExp(r'^\d+$');

String normalizeEmail(String email) => email.trim().toLowerCase();

String? validateEmail(String? value) {
  final email = normalizeEmail(value ?? '');
  if (email.isEmpty) return 'Enter your email address.';
  if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
  return null;
}

/// Supabase OTP length is configurable between 6 and 10 digits.
String? validateOtp(String? value) {
  final code = (value ?? '').trim();
  if (code.isEmpty) return 'Enter the code from your email.';
  if (!_digitsOnly.hasMatch(code)) return 'The code contains digits only.';
  if (code.length < otpMinLength || code.length > otpMaxLength) {
    return 'Enter the $otpMinLength–$otpMaxLength digit code from your email.';
  }
  return null;
}
