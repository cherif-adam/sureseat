import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/demo.dart';
import '../core/logger.dart';

/// Follows Supabase's auth state (`onAuthStateChange`) for the whole app.
///
/// When the session ends, whatever the screen, [onSignedOut] is called once;
/// the app uses it to return to Login. [sessionExpired] tells whether the
/// user asked for it ([signOut]) or not (session expired or revoked, user
/// deleted, refresh token refused), so Login can explain what happened.
class AuthController extends ChangeNotifier {
  AuthController({
    required Stream<AuthState> authStateChanges,
    required Session? initialSession,
    required Future<void> Function() signOutCall,
  }) : _session = initialSession,
       _signOutCall = signOutCall {
    _subscription = authStateChanges.listen(
      _onAuthState,
      onError: (Object error, StackTrace stack) =>
          Log.warning('Auth state stream', error),
    );
  }

  /// The controller of the running app, on `Supabase.instance`.
  factory AuthController.supabase() {
    final auth = Supabase.instance.client.auth;
    return AuthController(
      authStateChanges: auth.onAuthStateChange,
      initialSession: auth.currentSession,
      signOutCall: auth.signOut,
    );
  }

  final Future<void> Function() _signOutCall;
  late final StreamSubscription<AuthState> _subscription;

  Session? _session;
  bool _sessionExpired = false;

  /// While [signOut] runs: whether that sign-out counts as expired.
  bool? _signingOutExpired;

  /// Called once each time a signed-in session ends. `expired` is true when
  /// the user did not ask for it.
  void Function(bool expired)? onSignedOut;

  bool get isSignedIn => _session != null;
  User? get user => _session?.user;
  String? get userId => _session?.user.id;

  /// The shared demo account is signed in: the demo banner shows
  /// and a few rows hide.
  bool get isDemo => Demo.isDemoEmail(_session?.user.email);

  /// True after a sign-out the user didn't ask for, until the next sign-in.
  bool get sessionExpired => _sessionExpired;

  /// Signs the user out. With [expired], the sign-out is reported as an
  /// expired session (used by "Sign in again" after a session error).
  ///
  /// Supabase removes the local session before calling the server, so the
  /// user is signed out on this phone even when the server can't be reached.
  Future<void> signOut({bool expired = false}) async {
    if (!isSignedIn) return;
    _signingOutExpired = expired;
    try {
      await _signOutCall();
    } catch (error) {
      Log.warning('Sign-out (server side)', error);
    }
    // If the stream didn't report it (it always should), apply it here.
    if (isSignedIn) _apply(null, null);
    _signingOutExpired = null;
  }

  void _onAuthState(AuthState state) {
    if (state.event == AuthChangeEvent.tokenRefreshed && isSignedIn) {
      _session = state.session; // same user, new token: nothing to redraw
      return;
    }
    _apply(state.session, state.signOutReason);
  }

  void _apply(Session? session, SignOutReason? reason) {
    final wasSignedIn = isSignedIn;
    _session = session;
    if (wasSignedIn && session == null) {
      // Our own signOut() says what it was; otherwise Supabase tells
      // (refresh token refused, session missing...). No reason at all
      // means it didn't come from this app's sign-out button.
      _sessionExpired =
          _signingOutExpired ?? reason != SignOutReason.userInitiated;
      Log.info(_sessionExpired ? 'Session ended (expired)' : 'Signed out');
      notifyListeners();
      onSignedOut?.call(_sessionExpired);
    } else if (!wasSignedIn && session != null) {
      _sessionExpired = false;
      Log.info('Signed in');
      notifyListeners();
    } else if (session != null) {
      notifyListeners(); // user updated (name, email)
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
