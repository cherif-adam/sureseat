// App screenshots drawn by the app itself: five per language (French,
// English, Arabic), 1080 x 1920 (9:16), signed in as the demo account on
// the demo data only (FakeData.storeTables: the world reset_demo() builds),
// so the demo banner shows as it does in the app. Skipped by default; run
// on demand:
//   flutter test test/review/store_assets_test.dart --dart-define=STORE_ASSETS=true
// Writes docs/screenshots/<lang>-<n>.png (used by the README).
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/demo.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/find_ride_screen.dart';

import '../design/font_loader.dart';
import '../support/fake_backend.dart';

const _storeAssets = bool.fromEnvironment('STORE_ASSETS');
const _out = 'docs/screenshots';

void main() {
  setUpAll(() async {
    Log.sink = (_) {};
    await loadAppFonts();
    await initFakeSupabase();
    await initFormats();
    await setFakeEmail(FakeData.demoVisitorEmail);
    PackageInfo.setMockInitialValues(
      appName: 'SureSeat',
      packageName: 'com.sureseat.app',
      version: '1.0.0',
      buildNumber: '2',
      buildSignature: '',
    );
    Directory(_out).createSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  /// Writes the RepaintBoundary keyed 'shot' as a PNG.
  Future<void> save(WidgetTester tester, String file, double ratio) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_out/$file').writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<void> precacheLogo(WidgetTester tester) => tester
      .runAsync(
        () => precacheImage(
          const AssetImage('assets/logo.png'),
          tester.element(find.byKey(const Key('shot'))),
        ),
      )
      .then((_) {});

  /// Runs the app in [locale] on a 360 x 640 dp phone, reaches a screen and
  /// saves it at 3x (1080 x 1920). Signed in means the demo account.
  Future<void> phone(
    WidgetTester tester,
    String file, {
    required Locale locale,
    required bool signedIn,
    Future<void> Function(WidgetTester tester)? reach,
  }) async {
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.padding = const FakeViewPadding(top: 72, bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: 48);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    FakeData.storeData = true;
    debugDisableShadows = false;
    final auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: signedIn
          ? fakeSession(email: FakeData.demoVisitorEmail)
          : null,
      signOutCall: () async {},
    );
    try {
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('shot'),
          child: ChangeNotifierProvider(
            create: (_) => AppStateProvider(locale: locale),
            child: SureSeatApp(authController: auth),
          ),
        ),
      );
      await settle(tester);
      await precacheLogo(tester);
      await settle(tester);
      if (reach != null) await reach(tester);
      await save(tester, file, 3);
    } finally {
      debugDisableShadows = true;
      FakeData.storeData = false;
      await tester.pumpWidget(const SizedBox.shrink());
      unawaited(Supabase.instance.client.removeAllChannels());
      await tester.pump(const Duration(minutes: 2));
      auth.dispose();
      tester.view.reset();
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    }
  }

  void go(WidgetTester tester, String location) => GoRouter.of(
    tester.element(find.byType(FindRideScreen, skipOffstage: false)),
  ).go(location);

  // Login with "Try the demo", Search with results, a ride page,
  // Profile, Messages, then the first step of Publish.
  for (final (lang, locale) in const [
    ('fr', Locale('fr')),
    ('en', Locale('en')),
    ('ar', Locale('ar', 'TN')),
  ]) {
    testWidgets('phone screenshots ($lang)', (tester) async {
      // The build carries the demo account: "Try the demo" on
      // Login, and the demo banner once signed in to it.
      Demo.email = FakeData.demoVisitorEmail;
      Demo.password = 'demo-pass-1';
      try {
        await phone(
          tester,
          '$lang-1.png',
          locale: locale,
          signedIn: false,
          reach: (t) async {
            await t.ensureVisible(find.byKey(const Key('login_go_register')));
            await settle(t);
          },
        );
        await phone(
          tester,
          '$lang-2.png',
          locale: locale,
          signedIn: true,
          reach: (t) async {
            // The search button on top, then the results (once loaded).
            for (
              var i = 0;
              i < 40 &&
                  find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
              i++
            ) {
              await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 50)),
              );
              await t.pump(const Duration(milliseconds: 200));
            }
            t
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position
                .jumpTo(232);
            await settle(t);
          },
        );
        // A ride page: the driver, the seats, the meeting point, the
        // conditions, Contact and Book (Sousse → Tunis tomorrow, Mehdi K.).
        await phone(
          tester,
          '$lang-3.png',
          locale: locale,
          signedIn: true,
          reach: (t) async {
            go(t, '/search/ride/d03');
            await settle(t);
          },
        );
        await phone(
          tester,
          '$lang-4.png',
          locale: locale,
          signedIn: true,
          reach: (t) async {
            go(t, '/profile');
            await settle(t);
          },
        );
        await phone(
          tester,
          '$lang-5.png',
          locale: locale,
          signedIn: true,
          reach: (t) async {
            go(t, '/messages');
            await settle(t);
          },
        );
        // The first step of Publish a ride.
        await phone(
          tester,
          '$lang-6.png',
          locale: locale,
          signedIn: true,
          reach: (t) async {
            go(t, '/publish');
            await settle(t);
          },
        );
      } finally {
        Demo.email = '';
        Demo.password = '';
      }
    }, skip: !_storeAssets);
  }
}
