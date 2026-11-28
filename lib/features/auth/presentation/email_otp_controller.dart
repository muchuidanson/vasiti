import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository_provider.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_validators.dart';

class EmailOtpState {
  const EmailOtpState({this.isSubmitting = false, this.failure});

  final bool isSubmitting;
  final AuthFailure? failure;
}

class EmailOtpController extends Notifier<EmailOtpState> {
  @override
  EmailOtpState build() => const EmailOtpState();

  Future<bool> requestCode(String email) => _run(
    () =>
        ref.read(authRepositoryProvider).requestEmailOtp(normalizeEmail(email)),
  );

  Future<bool> verifyCode({required String email, required String code}) =>
      _run(
        () => ref
            .read(authRepositoryProvider)
            .verifyEmailOtp(email: normalizeEmail(email), token: code.trim()),
      );

  void clearFailure() {
    if (state.failure != null) state = const EmailOtpState();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (state.isSubmitting) return false;
    state = const EmailOtpState(isSubmitting: true);
    try {
      await action();
      if (ref.mounted) state = const EmailOtpState();
      return true;
    } on AuthFailure catch (failure) {
      if (ref.mounted) state = EmailOtpState(failure: failure);
      return false;
    }
  }
}

final requestOtpControllerProvider =
    NotifierProvider.autoDispose<EmailOtpController, EmailOtpState>(
      EmailOtpController.new,
    );

final verifyOtpControllerProvider =
    NotifierProvider.autoDispose<EmailOtpController, EmailOtpState>(
      EmailOtpController.new,
    );
