import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../domain/auth_validators.dart';
import 'auth_form_layout.dart';
import 'email_otp_controller.dart';

class VerifyOtpScreen extends ConsumerStatefulWidget {
  const VerifyOtpScreen({super.key, required this.email});

  /// Matches Supabase's default minimum interval between OTP emails.
  static const resendCooldown = Duration(seconds: 60);

  final String email;

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  Timer? _cooldownTimer;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _secondsLeft = VerifyOtpScreen.resendCooldown.inSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    // On success the auth state changes and the router leaves this screen.
    await ref
        .read(verifyOtpControllerProvider.notifier)
        .verifyCode(email: widget.email, code: _codeController.text);
  }

  Future<void> _resend() async {
    final sent = await ref
        .read(verifyOtpControllerProvider.notifier)
        .requestCode(widget.email);
    if (!sent || !mounted) return;
    _codeController.clear();
    _startCooldown();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('A new code was sent.')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(verifyOtpControllerProvider);
    final canResend = _secondsLeft <= 0 && !state.isSubmitting;

    return Scaffold(
      appBar: AppBar(),
      body: AuthFormLayout(
        title: 'Check your email',
        subtitle: 'Enter the code we sent to ${widget.email}.',
        children: [
          Form(
            key: _formKey,
            child: TextFormField(
              controller: _codeController,
              decoration: const InputDecoration(
                labelText: 'Code',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: otpMaxLength,
              textInputAction: TextInputAction.done,
              enabled: !state.isSubmitting,
              validator: validateOtp,
              onChanged: (_) =>
                  ref.read(verifyOtpControllerProvider.notifier).clearFailure(),
              onFieldSubmitted: (_) => _verify(),
            ),
          ),
          const SizedBox(height: 16),
          AuthErrorText(state.failure),
          SubmitButton(
            label: 'Verify',
            isLoading: state.isSubmitting,
            onPressed: _verify,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: canResend ? _resend : null,
            child: Text(
              _secondsLeft > 0
                  ? 'Resend code in ${_secondsLeft}s'
                  : 'Resend code',
            ),
          ),
          TextButton(
            onPressed: state.isSubmitting
                ? null
                : () => context.goNamed(AppRoutes.signIn),
            child: const Text('Use a different email'),
          ),
        ],
      ),
    );
  }
}
