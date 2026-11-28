import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:vasiti/app/app.dart';
import 'package:vasiti/app/router.dart';
import 'package:vasiti/features/auth/data/auth_repository_provider.dart';
import 'package:vasiti/features/auth/data/supabase_auth_repository.dart';
import 'package:vasiti/features/auth/data/unconfigured_auth_repository.dart';
import 'package:vasiti/features/auth/domain/auth_failure.dart';
import 'package:vasiti/features/auth/domain/auth_status.dart';
import 'package:vasiti/features/auth/domain/auth_validators.dart';
import 'package:vasiti/features/auth/presentation/auth_providers.dart';
import 'package:vasiti/features/auth/presentation/email_otp_controller.dart';
import 'package:vasiti/features/auth/presentation/sign_in_screen.dart';
import 'package:vasiti/features/auth/presentation/splash_screen.dart';
import 'package:vasiti/features/auth/presentation/verify_otp_screen.dart';
import 'package:vasiti/features/home/presentation/home_screen.dart';
import 'package:vasiti/features/posts/data/posts_providers.dart';
import 'package:vasiti/features/profile/data/supabase_profile_repository.dart';
import 'package:vasiti/features/profile/presentation/me_screen.dart';

import 'support/fake_auth_repository.dart';
import 'support/fake_posts_repository.dart';

Future<FakeAuthRepository> _pumpApp(
  WidgetTester tester, {
  FakeAuthRepository? repository,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeAuthRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        postsRepositoryProvider.overrideWithValue(FakePostsRepository()),
      ],
      child: const VasitiApp(),
    ),
  );
  settle ? await tester.pumpAndSettle() : await tester.pump();
  return repo;
}

String _location(WidgetTester tester) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(VasitiApp)),
  );
  return container
      .read(routerProvider)
      .routerDelegate
      .currentConfiguration
      .uri
      .toString();
}

void main() {
  group('validators', () {
    test('email', () {
      expect(validateEmail(''), isNotNull);
      expect(validateEmail('not-an-email'), isNotNull);
      expect(validateEmail('a@b'), isNotNull);
      expect(validateEmail('  Jane@Uni.ac.ke '), isNull);
      expect(normalizeEmail('  Jane@Uni.ac.ke '), 'jane@uni.ac.ke');
    });

    test('otp', () {
      expect(validateOtp(''), isNotNull);
      expect(validateOtp('12345'), isNotNull);
      expect(validateOtp('12ab56'), isNotNull);
      expect(validateOtp('12345678901'), isNotNull);
      expect(validateOtp('123456'), isNull);
      expect(validateOtp('1234567890'), isNull);
    });
  });

  group('mapAuthException', () {
    AuthFailureType map(AuthException e, [AuthOperation? op]) =>
        mapAuthException(e, op ?? AuthOperation.verifyOtp).type;

    test('maps Supabase error codes', () {
      expect(
        map(const AuthApiException('x', code: 'otp_expired')),
        AuthFailureType.invalidOrExpiredOtp,
      );
      expect(
        map(const AuthApiException('x', code: 'validation_failed')),
        AuthFailureType.invalidOrExpiredOtp,
      );
      expect(
        map(
          const AuthApiException('x', code: 'validation_failed'),
          AuthOperation.requestOtp,
        ),
        AuthFailureType.invalidEmail,
      );
      expect(
        map(const AuthApiException('x', code: 'over_email_send_rate_limit')),
        AuthFailureType.rateLimited,
      );
      expect(
        map(const AuthApiException('x', statusCode: '429')),
        AuthFailureType.rateLimited,
      );
      expect(
        map(const AuthApiException('x', code: 'otp_disabled')),
        AuthFailureType.signInDisabled,
      );
      expect(
        map(const AuthApiException('x', code: 'email_address_not_authorized')),
        AuthFailureType.emailDeliveryUnavailable,
      );
      expect(map(const AuthException('x')), AuthFailureType.unknown);
    });

    test('maps retryable fetch errors to network', () {
      expect(
        map(AuthRetryableFetchException(message: 'offline')),
        AuthFailureType.network,
      );
    });
  });

  group('authRedirect', () {
    Uri u(String path) => Uri.parse(path);

    test('unknown status holds on splash', () {
      expect(authRedirect(AuthStatus.unknown, u('/home')), '/splash');
      expect(authRedirect(AuthStatus.unknown, u('/splash')), isNull);
    });

    test('unauthenticated users can only reach the auth flow', () {
      for (final path in ['/', '/home', '/pods', '/me', '/splash']) {
        expect(authRedirect(AuthStatus.unauthenticated, u(path)), '/sign-in');
      }
      expect(authRedirect(AuthStatus.unauthenticated, u('/sign-in')), isNull);
      expect(
        authRedirect(AuthStatus.unauthenticated, u('/sign-in/verify?email=a')),
        isNull,
      );
    });

    test('authenticated users leave the auth flow', () {
      for (final path in ['/', '/splash', '/sign-in', '/sign-in/verify']) {
        expect(authRedirect(AuthStatus.authenticated, u(path)), '/home');
      }
      expect(authRedirect(AuthStatus.authenticated, u('/pods')), isNull);
    });
  });

  group('auth state', () {
    test('status follows the repository stream', () async {
      final repo = FakeAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      container.listen(authStatusProvider, (_, _) {});

      expect(container.read(authStatusProvider), AuthStatus.unknown);
      await container.read(authStateProvider.future);
      expect(container.read(authStatusProvider), AuthStatus.unauthenticated);

      await repo.verifyEmailOtp(email: 'a@b.co', token: '123456');
      await Future<void>.delayed(Duration.zero);
      expect(container.read(authStatusProvider), AuthStatus.authenticated);
    });

    test('controller exposes failures and normalises email', () async {
      final repo = FakeAuthRepository()
        ..requestFailure = const AuthFailure(AuthFailureType.rateLimited);
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      container.listen(requestOtpControllerProvider, (_, _) {});
      final controller = container.read(requestOtpControllerProvider.notifier);

      expect(await controller.requestCode(' A@B.co '), isFalse);
      expect(repo.requestedEmails, ['a@b.co']);
      expect(
        container.read(requestOtpControllerProvider).failure?.type,
        AuthFailureType.rateLimited,
      );

      repo.requestFailure = null;
      expect(await controller.requestCode('a@b.co'), isTrue);
      expect(container.read(requestOtpControllerProvider).failure, isNull);
    });

    test('unconfigured repository is signed out and refuses sign-in', () {
      const repo = UnconfiguredAuthRepository();
      expect(repo.authStateChanges(), emits(null));
      expect(
        repo.requestEmailOtp('a@b.co'),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.type,
            'type',
            AuthFailureType.notConfigured,
          ),
        ),
      );
    });
  });

  test('profile row parsing', () {
    final verified = profileFromRow({
      'id': 'u1',
      'display_name': null,
      'institution_email_verified_at': '2026-11-28T10:00:00Z',
      'institution': {'name': 'Test University'},
    });
    expect(verified.hasVerifiedInstitutionEmail, isTrue);
    expect(verified.institutionName, 'Test University');

    final personal = profileFromRow({
      'id': 'u2',
      'display_name': 'Jo',
      'institution_email_verified_at': null,
      'institution': null,
    });
    expect(personal.hasVerifiedInstitutionEmail, isFalse);
  });

  group('auth routing', () {
    testWidgets('shows splash while the session is being restored', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        repository: FakeAuthRepository(emitInitial: false),
        settle: false,
      );
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(_location(tester), '/splash');
    });

    testWidgets('signed-out users land on sign-in', (tester) async {
      await _pumpApp(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(_location(tester), '/sign-in');
    });

    testWidgets('restored session opens Home', (tester) async {
      await _pumpApp(
        tester,
        repository: FakeAuthRepository(initialUser: testUser),
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_location(tester), '/home');
    });

    testWidgets('verify route without email falls back to sign-in', (
      tester,
    ) async {
      await _pumpApp(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VasitiApp)),
      );
      container.read(routerProvider).go('/sign-in/verify');
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('full email OTP flow, then sign-out', (tester) async {
      final repo = await _pumpApp(tester);

      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(find.text('Enter your email address.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'nope');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(repo.requestedEmails, isEmpty);

      repo.requestGate = Completer<void>();
      await tester.enterText(find.byType(TextFormField), ' Jane@Uni.ac.ke');
      await tester.tap(find.text('Send code'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.requestGate!.complete();
      repo.requestGate = null;
      await tester.pumpAndSettle();

      expect(repo.requestedEmails, ['jane@uni.ac.ke']);
      expect(find.byType(VerifyOtpScreen), findsOneWidget);
      expect(find.textContaining('jane@uni.ac.ke'), findsOneWidget);
      expect(find.text('Resend code in 60s'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '000000');
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(find.textContaining('invalid or has expired'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), '123456');
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(repo.currentUser?.email, 'jane@uni.ac.ke');

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Me'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MeScreen), findsOneWidget);
      expect(find.text('jane@uni.ac.ke'), findsOneWidget);

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(_location(tester), '/sign-in');
    });

    testWidgets('shows request errors and the not-configured notice', (
      tester,
    ) async {
      final repo = FakeAuthRepository()
        ..requestFailure = const AuthFailure(AuthFailureType.network);
      await _pumpApp(tester, repository: repo);

      expect(find.text('Backend not configured'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'a@b.co');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Can't reach the server"), findsOneWidget);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('resend is enabled after the cooldown', (tester) async {
      final repo = await _pumpApp(tester);
      await tester.enterText(find.byType(TextFormField), 'a@b.co');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      await tester.pump(VerifyOtpScreen.resendCooldown);
      await tester.tap(find.text('Resend code'));
      await tester.pumpAndSettle();
      expect(repo.requestedEmails, ['a@b.co', 'a@b.co']);
      expect(find.text('A new code was sent.'), findsOneWidget);

      await tester.tap(find.text('Use a different email'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);
    });
  });
}
