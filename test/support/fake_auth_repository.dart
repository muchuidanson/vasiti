import 'dart:async';

import 'package:vasiti/features/auth/domain/auth_failure.dart';
import 'package:vasiti/features/auth/domain/auth_repository.dart';
import 'package:vasiti/features/auth/domain/auth_user.dart';

const testUser = AuthUser(id: 'user-1', email: 'student@example.com');

/// In-memory [AuthRepository]. The valid code is [validCode].
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initialUser, this.emitInitial = true})
    : _user = initialUser;

  static const validCode = '123456';

  /// When false, the auth stream never emits, simulating session restore.
  final bool emitInitial;
  final _changes = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;

  AuthFailure? requestFailure;
  final requestedEmails = <String>[];
  Completer<void>? requestGate;

  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> authStateChanges() {
    StreamSubscription<AuthUser?>? subscription;
    late final StreamController<AuthUser?> controller;
    controller = StreamController<AuthUser?>(
      onListen: () {
        if (emitInitial) controller.add(_user);
        subscription = _changes.stream.listen(controller.add);
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<void> requestEmailOtp(String email) async {
    requestedEmails.add(email);
    await requestGate?.future;
    if (requestFailure case final failure?) throw failure;
  }

  @override
  Future<void> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    if (token != validCode) {
      throw const AuthFailure(AuthFailureType.invalidOrExpiredOtp);
    }
    _setUser(AuthUser(id: 'user-1', email: email));
  }

  @override
  Future<void> signOut() async => _setUser(null);

  void _setUser(AuthUser? user) {
    _user = user;
    _changes.add(user);
  }
}
