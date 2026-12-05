// Profile → Settings. Every row is there and does what it says:
// language, blocked users, download my data, delete account (not in the
// demo, demo_mode_test.dart), contact support, version and build, who made
// the app, legal pages, licences and the towns' credit.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/legal.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/l10n/app_localizations_en.dart';
import 'package:sure_seat/l10n/app_localizations_fr.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/settings_screen.dart';

import 'support/fake_backend.dart';

void main() {
  final fr = AppLocalizationsFr();
  final en = AppLocalizationsEn();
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
      buildNumber: '2',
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
  });

  tearDown(() async {
    auth.dispose();
    await authEvents.close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// The whole app, signed in, on Profile → Settings.
  Future<void> openSettings(
    WidgetTester tester, {
    Locale locale = const Locale('fr'),
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(locale: locale),
        child: SureSeatApp(authController: auth),
      ),
    );
    await settle(tester);
    await tap(tester, 'nav_profile');
    await tap(tester, 'profile_settings');
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final client = Supabase.instance.client;
    unawaited(client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
    unawaited(client.realtime.disconnect());
    await tester.pump(const Duration(minutes: 2));
  }

  testWidgets('every row is there, with the version and build', (tester) async {
    await openSettings(tester);
    expect(find.text(fr.settingsTitle), findsOneWidget);
    for (final key in [
      'settings_language',
      'settings_blocked',
      'settings_download_data',
      'settings_delete_account',
      'settings_support',
      'settings_version',
      'settings_developer',
      'settings_terms',
      'settings_privacy',
      'settings_licences',
      'settings_places_credit',
    ]) {
      await tester.scrollUntilVisible(
        find.byKey(Key(key)),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    expect(find.text('1.0.0 (2)'), findsOneWidget);
    expect(find.text('Développé par Adam Cherif'), findsOneWidget);
    // Profile itself no longer repeats these rows.
    expect(find.byKey(const Key('profile_delete_account')), findsNothing);
    await leave(tester);
  });

  testWidgets('About says who made the app, the name whole in Arabic', (
    tester,
  ) async {
    await openSettings(tester, locale: const Locale('ar', 'TN'));
    final row = find.byKey(const Key('settings_developer'));
    await tester.scrollUntilVisible(
      row,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await settle(tester);
    // The Arabic sentence, with the name in Latin letters kept left to
    // right inside it (a Unicode isolate).
    final title = find.descendant(
      of: row,
      matching: find.textContaining('Adam Cherif'),
    );
    expect(title, findsOneWidget);
    final text = tester.widget<Text>(title).data!;
    expect(text, startsWith('من تطوير'));
    expect(text, contains('\u2066Adam Cherif\u2069'));
    // Right to left: the icon at the row's start, on the right.
    final icon = find.descendant(
      of: row,
      matching: find.byIcon(Icons.code_rounded),
    );
    expect(tester.getCenter(icon).dx, greaterThan(tester.getCenter(title).dx));
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('Language switches the app, Blocked users opens its page', (
    tester,
  ) async {
    await openSettings(tester);
    await tap(tester, 'settings_language');
    await tap(tester, 'language_en');
    expect(find.text(en.settingsTitle), findsOneWidget);
    await tap(tester, 'settings_blocked');
    expect(find.text(en.blockedUsersTitle), findsWidgets);
    await leave(tester);
  });

  testWidgets('Contact support writes an email with the version', (
    tester,
  ) async {
    final opened = <Uri>[];
    final launch = SettingsScreen.launch;
    SettingsScreen.launch = (uri) async {
      opened.add(uri);
      return true;
    };
    addTearDown(() => SettingsScreen.launch = launch);
    await openSettings(tester);
    await tap(tester, 'settings_support');
    expect(opened, hasLength(1));
    final uri = opened.single;
    expect(uri.scheme, 'mailto');
    expect(uri.path, Legal.supportEmail);
    expect(
      uri.query,
      contains('subject=${Uri.encodeComponent(fr.supportEmailSubject)}'),
    );
    expect(uri.query, contains(Uri.encodeComponent('1.0.0 (2)')));
    expect(find.byType(SnackBar), findsNothing);
    await leave(tester);
  });

  testWidgets('without an email app: the address, and Copy copies it', (
    tester,
  ) async {
    final launch = SettingsScreen.launch;
    SettingsScreen.launch = (uri) async => false;
    addTearDown(() => SettingsScreen.launch = launch);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openSettings(tester);
    await tap(tester, 'settings_support');
    expect(find.text(fr.supportNoEmailApp(Legal.supportEmail)), findsOneWidget);
    await tester.tap(find.text(fr.copyAction));
    await settle(tester);
    expect(copied, Legal.supportEmail);
    expect(find.text(fr.supportEmailCopied), findsOneWidget);
    await leave(tester);
  });

  test('the support email encodes spaces as %20, never +', () {
    final uri = supportEmailUri(subject: 'a b', body: 'c d\n');
    expect(
      uri.toString(),
      'mailto:${Legal.supportEmail}?subject=a%20b&body=c%20d%0A',
    );
  });
}
