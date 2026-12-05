// My trips on the fake backend. Driver: upcoming and past rides,
// pending requests, Cancel with a required reason, passengers with Accept
// and Decline. Passenger: the status timeline, who cancelled and why,
// Withdraw with an optional reason. Every change is one database function.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/models/ride.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/my_history_screen.dart';
import 'package:sure_seat/screens/my_rides_screen.dart';
import 'package:sure_seat/screens/ride_details_screen.dart';

import 'support/fake_backend.dart';

void main() {
  late AuthController auth;

  setUpAll(() async {
    Log.sink = (_) {};
    await initFakeSupabase();
    await initFormats();
  });

  setUp(() {
    auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: fakeSession(),
      signOutCall: () async {},
    );
    FakeData.writes.clear();
  });

  tearDown(() => auth.dispose());

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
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
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(Supabase.instance.client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
  }

  Finder card(String id) => find.byKey(ValueKey('ride_card_$id'));
  Finder inCard(String id, String key) =>
      find.descendant(of: card(id), matching: find.byKey(Key(key)));
  List<String> calls() => [for (final (name, _) in FakeData.writes) name];

  testWidgets('driver: upcoming and past rides, pending requests, Cancel', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: MyRidesScreen()));
    expect(find.byKey(const Key('trips_section_upcoming')), findsOneWidget);
    expect(find.byKey(const Key('trips_section_past')), findsOneWidget);
    // r2: upcoming, one pending request, can be cancelled.
    expect(inCard('r2', 'ride_pending_count'), findsOneWidget);
    expect(find.text('1 demande en attente'), findsOneWidget);
    expect(inCard('r2', 'my_ride_cancel'), findsOneWidget);
    // r4 left yesterday, past its estimated arrival: "Trajet effectué",
    // the passengers' wording too; no Cancel.
    expect(inCard('r4', 'ride_state_done'), findsOneWidget);
    expect(
      find.descendant(of: card('r4'), matching: find.text('Trajet effectué')),
      findsOneWidget,
    );
    expect(inCard('r4', 'my_ride_cancel'), findsNothing);
    expect(find.byKey(const Key('my_ride_delete')), findsNothing);

    await tap(tester, inCard('r2', 'my_ride_cancel'));
    expect(find.text('Annuler ce trajet ?'), findsOneWidget);
    // A reason is required.
    await tap(tester, find.byKey(const Key('cancel_confirm')));
    expect(find.text('Choisissez une raison.'), findsOneWidget);
    // "Other" needs a few words.
    await tap(tester, find.byKey(const Key('cancel_preset_2')));
    await tap(tester, find.byKey(const Key('cancel_confirm')));
    expect(find.text('Dites pourquoi en quelques mots.'), findsOneWidget);
    expect(calls(), isEmpty);
    // A code is stored, never the French label.
    await tap(tester, find.byKey(const Key('cancel_preset_1')));
    await tap(tester, find.byKey(const Key('cancel_confirm')));
    expect(find.text('Trajet annulé.'), findsOneWidget);
    final (name, params) = FakeData.writes.single;
    expect(name, 'cancel_ride');
    expect(params, {
      'p_ride_id': 'r2',
      'p_reason_code': 'car_breakdown',
      'p_reason': null,
    });
    await leave(tester);
  });

  testWidgets('driver: Keep closes the sheet and changes nothing', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: MyRidesScreen()));
    await tap(tester, inCard('r2', 'my_ride_cancel'));
    await tap(tester, find.byKey(const Key('cancel_keep')));
    expect(find.text('Annuler ce trajet ?'), findsNothing);
    expect(calls(), isEmpty);
    await leave(tester);
  });

  testWidgets("driver's ride page: passengers, Decline; no seat to accept", (
    tester,
  ) async {
    await pump(
      tester,
      RideDetailsScreen(
        rideId: 'r2',
        initial: Ride.fromJson(FakeData.rideMine),
      ),
    );
    expect(find.text('Passagers'), findsOneWidget);
    expect(find.text(FakeData.passengerName), findsOneWidget);
    expect(find.byKey(const Key('details_cancel_ride')), findsOneWidget);
    // r2 is full: the pending request can't be accepted, only declined.
    final accept = tester.widget<AppButton>(
      find.byKey(const Key('passenger_accept')),
    );
    expect(accept.onPressed, isNull);
    await tap(tester, find.byKey(const Key('passenger_reject')));
    expect(calls(), ['reject_booking']);
    expect(FakeData.writes.single.$2, {'p_booking_id': 'b2'});
    expect(find.text('Réservation refusée.'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('passenger: timeline, who cancelled and why, Withdraw', (
    tester,
  ) async {
    await pump(tester, const Scaffold(body: MyHistoryScreen()));
    // b1: a pending request on r1, upcoming.
    expect(find.byKey(const Key('history_section_upcoming')), findsOneWidget);
    expect(find.byKey(const Key('history_timeline')), findsOneWidget);
    expect(find.text('En attente'), findsOneWidget);
    // b3: r3 was cancelled by its driver, with a reason.
    expect(find.text('Annulé par le conducteur'), findsOneWidget);
    expect(find.text('Raison : ${FakeData.cancelReason}'), findsOneWidget);
    expect(find.byKey(const Key('history_cancel')), findsOneWidget);

    await tap(tester, find.byKey(const Key('history_cancel')));
    expect(find.text('Annuler votre réservation ?'), findsOneWidget);
    // The reason is optional.
    await tap(tester, find.byKey(const Key('cancel_confirm')));
    expect(find.text('Réservation annulée.'), findsOneWidget);
    final (name, params) = FakeData.writes.single;
    expect(name, 'cancel_booking');
    expect(params, {
      'p_booking_id': 'b1',
      'p_reason_code': null,
      'p_reason': null,
    });
    expect(tester.takeException(), isNull);
    await leave(tester);
  });
}
