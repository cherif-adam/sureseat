// The navigation shell on the fake backend: the five tabs, each
// keeping its state, Android back, pushed pages, and the session's end
// returning to Login from anywhere.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/booking_requests_screen.dart';

import 'support/fake_backend.dart';

void main() {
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
      signOutCall: () async => authEvents.add(
        const AuthState(
          AuthChangeEvent.signedOut,
          null,
          signOutReason: SignOutReason.userInitiated,
        ),
      ),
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

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(locale: const Locale('fr')),
        child: SureSeatApp(authController: auth),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

  /// Android back (button or completed gesture).
  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  /// Unmounts the app and lets realtime timers run out.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final client = Supabase.instance.client;
    unawaited(client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
    unawaited(client.realtime.disconnect());
    await tester.pump(const Duration(minutes: 2));
  }

  final searchTitle = find.text('Où allez-vous ?');

  testWidgets('signed in, the app opens on Search with five tabs', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(searchTitle, findsOneWidget);
    for (final tab in ['search', 'publish', 'trips', 'messages', 'profile']) {
      expect(find.byKey(Key('nav_$tab')), findsOneWidget, reason: tab);
      final size = tester.getSize(find.byKey(Key('nav_$tab')));
      expect(size.height, greaterThanOrEqualTo(48), reason: tab);
    }
    await leave(tester);
  });

  testWidgets('signed out, the app opens on Login', (tester) async {
    auth = AuthController(
      authStateChanges: authEvents.stream,
      initialSession: null,
      signOutCall: () async {},
    );
    await pumpApp(tester);
    expect(find.byKey(const Key('login_email')), findsOneWidget);
    expect(find.byKey(const Key('nav_search')), findsNothing);
    await leave(tester);
  });

  testWidgets('a tab keeps its state; back from a tab returns to Search', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'nav_trips');
    await tap(tester, 'trips_driver');
    expect(find.byKey(const Key('trips_requests')), findsOneWidget);

    await tap(tester, 'nav_profile');
    expect(find.text(FakeData.meName), findsOneWidget);
    await tap(tester, 'nav_trips');
    // Still on the driver side.
    expect(find.byKey(const Key('trips_requests')), findsOneWidget);

    await back(tester);
    expect(searchTitle, findsOneWidget);
    expect(find.byKey(const Key('trips_requests')), findsNothing);
    await leave(tester);
  });

  testWidgets('back on Search hands the app back to the system', (
    tester,
  ) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpApp(tester);
    await back(tester);
    expect(calls, contains('SystemNavigator.pop'));
    await leave(tester);
  });

  testWidgets('a page pushed in a tab pops before the tab changes', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'nav_trips');
    await tap(tester, 'trips_driver');
    await tap(tester, 'trips_requests');
    expect(find.byType(BookingRequestsScreen), findsOneWidget);
    // The tab bar stays: the page is in the tab's own stack.
    expect(find.byKey(const Key('nav_trips')), findsOneWidget);

    await back(tester);
    expect(find.byType(BookingRequestsScreen), findsNothing);
    expect(find.byKey(const Key('trips_requests')), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a chat covers the tab bar and returns to its tab', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'nav_messages');
    await tester.tap(find.byKey(const ValueKey('conversation_r1_$meId')));
    await settle(tester);
    expect(find.byKey(const Key('chat_input')), findsOneWidget);
    expect(find.byKey(const Key('nav_messages')), findsNothing);

    await back(tester);
    expect(find.byKey(const Key('chat_input')), findsNothing);
    expect(find.byKey(const Key('nav_messages')), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a session that ends shows Login, whatever the page', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'nav_trips');
    await tap(tester, 'trips_driver');
    await tap(tester, 'trips_requests');
    authEvents.add(const AuthState(AuthChangeEvent.signedOut, null));
    await settle(tester);
    expect(find.byKey(const Key('login_email')), findsOneWidget);
    expect(
      find.byType(BookingRequestsScreen, skipOffstage: false),
      findsNothing,
    );
    expect(find.byKey(const Key('nav_trips')), findsNothing);
    await leave(tester);
  });

  testWidgets('Profile: sign-out after confirming returns to Login', (
    tester,
  ) async {
    await pumpApp(tester);
    await tap(tester, 'nav_profile');
    await tester.ensureVisible(find.byKey(const Key('profile_sign_out')));
    await tester.pump();
    await tap(tester, 'profile_sign_out');
    await tap(tester, 'sign_out_confirm');
    expect(find.byKey(const Key('login_email')), findsOneWidget);
    await leave(tester);
  });
}
