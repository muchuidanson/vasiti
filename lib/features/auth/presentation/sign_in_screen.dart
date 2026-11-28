import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/config/app_config.dart';
import '../domain/auth_validators.dart';
import 'auth_form_layout.dart';
import 'email_otp_controller.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final email = normalizeEmail(_emailController.text);
    final sent = await ref
        .read(requestOtpControllerProvider.notifier)
        .requestCode(email);
    if (sent && mounted) {
      context.goNamed(AppRoutes.verifyOtp, queryParameters: {'email': email});
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(requestOtpControllerProvider);
    final isConfigured = ref.watch(appConfigProvider).isSupabaseConfigured;

    return Scaffold(
      body: AuthFormLayout(
        title: 'Sign in to Vasiti',
        subtitle:
            "Enter your email and we'll send you a one-time code. "
            'New here? The same step creates your account.',
        children: [
          if (!isConfigured)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Card(
                child: ListTile(
                  leading: Icon(Icons.cloud_off),
                  title: Text('Backend not configured'),
                  subtitle: Text(
                    'Run with --dart-define-from-file=.env to enable sign-in.',
                  ),
                ),
              ),
            ),
          Form(
            key: _formKey,
            child: TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.done,
              enabled: !state.isSubmitting,
              validator: validateEmail,
              onChanged: (_) => ref
                  .read(requestOtpControllerProvider.notifier)
                  .clearFailure(),
              onFieldSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 16),
          AuthErrorText(state.failure),
          SubmitButton(
            label: 'Send code',
            isLoading: state.isSubmitting,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
