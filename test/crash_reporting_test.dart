// What reaches Crashlytics, with a fake recorder (no Firebase here).
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/core/crash_reporting.dart';
import 'package:sure_seat/core/logger.dart';

void main() {
  // install() replaces process-wide hooks: each test puts them back.
  late FlutterExceptionHandler? flutterOnError;
  late ErrorCallback? platformOnError;
  late void Function(Object, StackTrace?, String)? logOnError;
  late void Function(String) logSink;

  setUp(() {
    flutterOnError = FlutterError.onError;
    platformOnError = PlatformDispatcher.instance.onError;
    logOnError = Log.onError;
    logSink = Log.sink;
    Log.sink = (_) {};
  });

  tearDown(() {
    FlutterError.onError = flutterOnError;
    PlatformDispatcher.instance.onError = platformOnError;
    Log.onError = logOnError;
    Log.sink = logSink;
  });

  test('uncaught errors are fatal, errors logged by the app are not', () {
    final flutterErrors = <FlutterErrorDetails>[];
    final recorded = <(String, Object?, bool)>[];
    CrashReporting.install(
      onFlutterError: flutterErrors.add,
      recordError: (error, stack, {Object? reason, bool fatal = false}) async {
        recorded.add((error.toString(), reason, fatal));
      },
    );

    // A build, layout or paint error goes to Crashlytics' Flutter handler.
    final details = FlutterErrorDetails(exception: StateError('build'));
    FlutterError.onError!(details);
    expect(flutterErrors, [details]);

    // Any other uncaught error is recorded as fatal, and handled.
    final handled = PlatformDispatcher.instance.onError!(
      StateError('async'),
      StackTrace.current,
    );
    expect(handled, isTrue);

    // An error the app logs is recorded as non-fatal, with its context.
    Log.error('load rides', StateError('unexpected'), StackTrace.current);

    expect(recorded, [
      ('Bad state: async', null, true),
      ('Bad state: unexpected', 'load rides', false),
    ]);
  });
}
