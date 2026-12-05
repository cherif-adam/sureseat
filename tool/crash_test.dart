// Crash reporting check: the real app, plus one uncaught Dart error
// 15 seconds after it starts. An entry point of its own, so it never ships:
// only a build that names it with -t contains it. For the developer's phone
// only, never for Play:
//
//   flutter build apk --flavor prod -t tool/crash_test.dart --obfuscate
//     --split-debug-info=build/symbols --dart-define-from-file=env/prod.json
//   firebase crashlytics:symbols:upload --app=<prod app id> build/symbols
//
// Install it, open it, wait for the error, then open the app again:
// Crashlytics sends a fatal report at the next start. The report shows
// "SureSeat test crash" with a readable stack once the symbols are uploaded.
// Then reinstall the normal prod build.
import 'dart:async';

import 'package:sure_seat/main.dart' as app;

Future<void> main() async {
  await app.main();
  Timer(const Duration(seconds: 15), () {
    throw StateError('SureSeat test crash');
  });
}
