import 'package:flutter/foundation.dart';

/// The app's logger, used instead of `print`.
///
/// Debug and profile builds write to the console (logcat on Android).
/// Release builds write nothing to the console; errors still reach
/// [onError], where crash reporting is plugged in (Crashlytics).
///
/// Never log personal data (emails, names, phone numbers, message text):
/// log what happened and the error, not the user's content.
class Log {
  Log._();

  /// Receives every error logged with [error]. Set once at startup by the
  /// crash reporter; null until then.
  static void Function(Object error, StackTrace? stack, String context)?
  onError;

  /// Where console lines go. Tests replace it to capture the output.
  @visibleForTesting
  static void Function(String line) sink = _console;

  static void _console(String line) => debugPrint(line);

  // l10n-ignore-start: console output, never on screen
  static void debug(String message) => _write('D', message);

  static void info(String message) => _write('I', message);

  static void warning(String message, [Object? error]) =>
      _write('W', error == null ? message : '$message: $error');

  static void error(String context, Object error, [StackTrace? stack]) {
    _write('E', '$context: $error');
    if (stack != null && !kReleaseMode) _write('E', stack.toString());
    onError?.call(error, stack, context);
  }

  static void _write(String level, String message) {
    if (kReleaseMode) return;
    sink('[SureSeat/$level] $message');
    // l10n-ignore-end
  }
}
