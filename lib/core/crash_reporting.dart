import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'logger.dart';

/// Records one error: [fatal] for an uncaught one, [reason] says where it
/// happened. `FirebaseCrashlytics.recordError` in the app.
typedef ErrorRecorder =
    Future<void> Function(
      Object error,
      StackTrace? stack, {
      Object? reason,
      bool fatal,
    });

/// Crash reporting with Firebase Crashlytics (Crashlytics on, Analytics
/// off).
///
/// Release and profile builds send to SureSeat's Firebase project: native
/// crashes, uncaught Dart errors (as fatal) and the errors logged with
/// [Log.error] (as non-fatal). Debug builds send nothing and keep Flutter's
/// own error output.
///
/// Reports carry the error, its stack and where it happened, never personal
/// data: no user ID, email, name or message text (see [Log]).
class CrashReporting {
  CrashReporting._();

  /// Called once at startup, before anything else can fail.
  static Future<void> init() async {
    try {
      // The Firebase settings come from android/app/google-services.json,
      // compiled into the app by the Google Services Gradle plugin.
      await Firebase.initializeApp();
    } catch (error) {
      Log.warning('Firebase failed to start, crash reporting is off', error);
      return;
    }
    final crashlytics = FirebaseCrashlytics.instance;
    // Persisted by the SDK, so set on every start.
    await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
    if (kDebugMode) return;
    install(
      onFlutterError: crashlytics.recordFlutterFatalError,
      recordError: crashlytics.recordError,
    );
  }

  /// Routes uncaught errors and [Log.error] to the crash reporter.
  @visibleForTesting
  static void install({
    required void Function(FlutterErrorDetails details) onFlutterError,
    required ErrorRecorder recordError,
  }) {
    // Errors in build, layout and paint.
    FlutterError.onError = onFlutterError;
    // Every other uncaught error (async code, platform channels).
    PlatformDispatcher.instance.onError = (error, stack) {
      recordError(error, stack, fatal: true);
      return true;
    };
    // Errors the app caught but didn't expect (AppErrorKind.unknown).
    Log.onError = (error, stack, context) {
      recordError(error, stack, reason: context);
    };
  }
}
