import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/providers/auth_controller.dart';

Session session(String userId) => Session(
  accessToken: 'token-$userId',
  tokenType: 'bearer',
  user: User(
    id: userId,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-11-17T00:00:00Z',
  ),
);

/// A fake Supabase auth: a stream we drive, and a sign-out that behaves like
/// gotrue's (it emits `signedOut` with the userInitiated reason, then may
/// fail on the server call).
class FakeAuth {
  final changes = StreamController<AuthState>.broadcast();
  int signOutCalls = 0;
  Exception? signOutError;
  bool emitOnSignOut = true;

  Future<void> signOut() async {
    signOutCalls++;
    if (emitOnSignOut) {
      changes.add(
        const AuthState(
          AuthChangeEvent.signedOut,
          null,
          signOutReason: SignOutReason.userInitiated,
        ),
      );
    }
    await Future<void>.delayed(Duration.zero); // the server call
    if (signOutError != null) throw signOutError!;
  }

  void emit(AuthChangeEvent event, Session? s, {SignOutReason? reason}) =>
      changes.add(AuthState(event, s, signOutReason: reason));
}

void main() {
  late FakeAuth auth;
  late AuthController controller;
  late List<bool> signOuts;
  late int notifications;

  AuthController build({Session? initial}) {
    final c = AuthController(
      authStateChanges: auth.changes.stream,
      initialSession: initial,
      signOutCall: auth.signOut,
    );
    c.onSignedOut = signOuts.add;
    c.addListener(() => notifications++);
    return c;
  }

  setUp(() {
    Log.sink = (_) {};
    auth = FakeAuth();
    signOuts = [];
    notifications = 0;
  });

  tearDown(() async {
    controller.dispose();
    await auth.changes.close();
  });

  test('starts from the stored session', () {
    controller = build(initial: session('u1'));
    expect(controller.isSignedIn, isTrue);
    expect(controller.userId, 'u1');

    controller.dispose();
    controller = build();
    expect(controller.isSignedIn, isFalse);
    expect(controller.userId, isNull);
  });

  test('a revoked or expired session returns to Login as "expired"', () async {
    controller = build(initial: session('u1'));
    auth.emit(
      AuthChangeEvent.signedOut,
      null,
      reason: SignOutReason.sessionExpired,
    );
    await pumpEventQueue();

    expect(controller.isSignedIn, isFalse);
    expect(controller.sessionExpired, isTrue);
    expect(signOuts, [true]);
    expect(notifications, 1);
  });

  test('a sign-out with no reason is treated as expired', () async {
    controller = build(initial: session('u1'));
    auth.emit(AuthChangeEvent.signedOut, null);
    await pumpEventQueue();
    expect(signOuts, [true]);
  });

  test('the user signing out returns to Login, not as expired', () async {
    controller = build(initial: session('u1'));
    await controller.signOut();
    await pumpEventQueue();

    expect(auth.signOutCalls, 1);
    expect(controller.isSignedIn, isFalse);
    expect(controller.sessionExpired, isFalse);
    expect(signOuts, [false]);
  });

  test(
    '"Sign in again" after a session error is reported as expired',
    () async {
      controller = build(initial: session('u1'));
      await controller.signOut(expired: true);
      await pumpEventQueue();
      expect(signOuts, [true]);
    },
  );

  test('a failed server call still signs out on the phone, once', () async {
    controller = build(initial: session('u1'));
    auth.signOutError = AuthRetryableFetchException(message: 'offline');
    await controller.signOut();
    await pumpEventQueue();

    expect(controller.isSignedIn, isFalse);
    expect(signOuts, [false]);
  });

  test('signs out locally even if the stream never reports it', () async {
    controller = build(initial: session('u1'));
    auth.emitOnSignOut = false;
    await controller.signOut();
    await pumpEventQueue();

    expect(controller.isSignedIn, isFalse);
    expect(signOuts, [false]);
  });

  test('signOut while signed out does nothing', () async {
    controller = build();
    await controller.signOut();
    expect(auth.signOutCalls, 0);
    expect(signOuts, isEmpty);
  });

  test(
    'sign-in clears the expired flag; token refresh redraws nothing',
    () async {
      controller = build(initial: session('u1'));
      auth.emit(
        AuthChangeEvent.signedOut,
        null,
        reason: SignOutReason.sessionExpired,
      );
      await pumpEventQueue();
      expect(controller.sessionExpired, isTrue);

      auth.emit(AuthChangeEvent.signedIn, session('u2'));
      await pumpEventQueue();
      expect(controller.isSignedIn, isTrue);
      expect(controller.userId, 'u2');
      expect(controller.sessionExpired, isFalse);
      final before = notifications;

      auth.emit(AuthChangeEvent.tokenRefreshed, session('u2'));
      await pumpEventQueue();
      expect(notifications, before);
      expect(signOuts, [true]);
    },
  );

  test('a second signedOut event does not navigate twice', () async {
    controller = build(initial: session('u1'));
    auth.emit(
      AuthChangeEvent.signedOut,
      null,
      reason: SignOutReason.sessionExpired,
    );
    auth.emit(
      AuthChangeEvent.signedOut,
      null,
      reason: SignOutReason.sessionExpired,
    );
    await pumpEventQueue();
    expect(signOuts, [true]);
  });

  test('errors on the auth stream are logged, not thrown', () async {
    controller = build(initial: session('u1'));
    auth.changes.addError(const AuthException('refresh failed'));
    await pumpEventQueue();
    expect(controller.isSignedIn, isTrue);
  });
}
