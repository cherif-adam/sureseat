// Demo mode on the fake backend. "Try the demo" on Login signs in
// with the build's demo account; a demo session shows the banner on every
// screen and hides the phone field, the photo picker and Delete account.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/demo.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/l10n/app_localizations_fr.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/edit_profile_screen.dart';
import 'package:sure_seat/screens/login_screen.dart';

import 'support/fake_backend.dart';

void main() {
  final fr = AppLocalizationsFr();
  late StreamController<AuthState> authEvents;
  late AuthController auth;

  setUpAll(() async {
    Log.sink = (_) {};
    await initFakeSupabase();
    await initFormats();
    PackageInfo.setMockInitialValues(
      appName: 'SureSeat',
      packageName: 'com.sureseat.app.dev',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  setUp(() {
    authEvents = StreamController<AuthState>.broadcast();
    auth = AuthController(
      authStateChanges: authEvents.stream,
      initialSession: fakeSession(),
      signOutCall: () async {},
    );
    FakeData.signIns = 0;
  });

  tearDown(() async {
    auth.dispose();
    await authEvents.close();
    Demo.email = '';
    Demo.password = '';
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpScreen(WidgetTester tester, Widget home) async {
    phone(tester);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppStateProvider()),
          ChangeNotifierProvider<AuthController>.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          supportedLocales: appLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> pumpApp(WidgetTester tester) async {
    phone(tester);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(locale: const Locale('fr')),
        child: SureSeatApp(authController: auth),
      ),
    );
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final client = Supabase.instance.client;
    unawaited(client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
    unawaited(client.realtime.disconnect());
    await tester.pump(const Duration(minutes: 2));
  }

  final tryDemo = find.byKey(const Key('login_try_demo'));
  final banner = find.byKey(const Key('demo_banner'));

  testWidgets('Login hides "Try the demo" in a build without the account', (
    tester,
  ) async {
    await pumpScreen(tester, const LoginScreen());
    expect(tryDemo, findsNothing);
  });

  testWidgets('"Try the demo" signs in once with the demo account', (
    tester,
  ) async {
    Demo.email = 'demo-visitor@example.com';
    Demo.password = 'demo-pass-1';
    await pumpScreen(tester, const LoginScreen());
    expect(tryDemo, findsOneWidget);
    await tester.ensureVisible(tryDemo);
    await tester.tap(tryDemo);
    await settle(tester);
    expect(FakeData.signIns, 1);
  });

  testWidgets('a wrong demo password says the demo is unavailable', (
    tester,
  ) async {
    Demo.email = 'demo-visitor@example.com';
    Demo.password = FakeData.wrongPassword;
    await pumpScreen(tester, const LoginScreen());
    await tester.ensureVisible(tryDemo);
    await tester.tap(tryDemo);
    await settle(tester);
    expect(find.text(fr.demoUnavailable), findsOneWidget);
  });

  testWidgets('a real session has no banner and keeps Delete account', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(banner, findsNothing);
    await tester.tap(find.byKey(const Key('nav_profile')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('profile_settings')));
    await settle(tester);
    expect(find.byKey(const Key('settings_delete_account')), findsOneWidget);
    await leave(tester);
  });

  testWidgets(
    'a demo session shows the banner on every tab and hides Delete account',
    (tester) async {
      Demo.email = FakeData.email;
      Demo.password = 'demo-pass-1';
      await pumpApp(tester);
      expect(banner, findsOneWidget);
      expect(find.text(fr.demoBanner), findsOneWidget);
      for (final tab in ['publish', 'trips', 'messages', 'profile']) {
        await tester.tap(find.byKey(Key('nav_$tab')));
        await settle(tester);
        expect(banner, findsOneWidget, reason: tab);
      }
      expect(find.text(fr.demoAccountSubtitle), findsOneWidget);
      // The banner sits above the screens: nothing is drawn under it.
      final bannerBottom = tester.getBottomLeft(banner).dy;
      final shellTop = tester.getTopLeft(find.byType(Navigator).first).dy;
      expect(shellTop, greaterThanOrEqualTo(bannerBottom));
      await tester.tap(find.byKey(const Key('profile_settings')));
      await settle(tester);
      expect(banner, findsOneWidget, reason: 'settings');
      expect(find.byKey(const Key('settings_blocked')), findsOneWidget);
      expect(find.byKey(const Key('settings_delete_account')), findsNothing);
      await leave(tester);
    },
  );

  testWidgets('Edit profile in a demo session: no phone, no photo picker', (
    tester,
  ) async {
    Demo.email = FakeData.email;
    Demo.password = 'demo-pass-1';
    var picked = 0;
    final pick = EditProfileScreen.pickPhoto;
    EditProfileScreen.pickPhoto = () async {
      picked++;
      return null;
    };
    addTearDown(() => EditProfileScreen.pickPhoto = pick);
    await pumpScreen(
      tester,
      const EditProfileScreen(currentName: FakeData.meName),
    );
    expect(find.byKey(const Key('edit_profile_phone')), findsNothing);
    expect(find.byKey(const Key('edit_profile_demo_note')), findsOneWidget);
    await tester.tap(find.byKey(const Key('edit_profile_photo')));
    await settle(tester);
    expect(picked, 0);
  });
}
