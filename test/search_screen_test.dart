// The Search tab on the fake backend: states, the place
// picker, filters, popular routes, the booking sheet and the details page.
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
import 'package:sure_seat/screens/find_ride_screen.dart';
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
  });

  tearDown(() {
    auth.dispose();
    FakeData.emptyTables = {};
    FakeData.offlineTables = {};
  });

  Future<void> pumpSearch(
    WidgetTester tester, {
    Widget home = const FindRideScreen(),
  }) async {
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

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(Supabase.instance.client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
  }

  /// A few frames, so transitions (sheets) start and finish and the fake
  /// backend answers.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Finder card(String id) => find.byKey(ValueKey('ride_card_$id'));
  Finder inCard(String id, String key) =>
      find.descendant(of: card(id), matching: find.byKey(Key(key)));
  Finder textIn(String key, String text) => find.descendant(
    of: find.byKey(Key(key)),
    matching: find.text(text),
    matchRoot: true,
  );

  testWidgets('offline: the offline state, never "no rides"', (tester) async {
    FakeData.offlineTables = {'rides'};
    await pumpSearch(tester);
    // Supabase retries a failed read before giving up.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byKey(const Key('state_offline')), findsOneWidget);
    expect(find.text('Aucun trajet trouvé'), findsNothing);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('filters that match nothing: the empty state clears them', (
    tester,
  ) async {
    await pumpSearch(tester);
    expect(card('r1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('search_filters')));
    await settle(tester);
    // The time of day needs a date first: the hint says so, and a tap on
    // a disabled chip opens the date picker.
    expect(
      find.text('Choisissez une date pour filtrer par heure.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('filter_time_morning')));
    await settle(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await settle(tester);
    expect(find.byType(DatePickerDialog), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('filter_ac')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter_ac')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filters_apply')));
    await settle(tester);

    // r1 says nothing about A/C, so it is not a ride with A/C.
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
    expect(find.text('Filtres (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('state_action')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('state_action')));
    await settle(tester);
    expect(card('r1'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('rides come by day; a full one never comes', (tester) async {
    await pumpSearch(tester);
    final day = DateTime.now().add(const Duration(days: 3));
    final label = Formats.of(
      tester.element(find.byType(FindRideScreen)),
    ).pickedDay(day).toUpperCase();
    expect(find.text(label), findsOneWidget);
    // r2 is full (0 seats): the server leaves it out.
    expect(card('r2'), findsNothing);
    expect(find.text('1 résultat'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('pages of 20 load as the list scrolls, without repeats', (
    tester,
  ) async {
    FakeData.extraRides = 45;
    addTearDown(() => FakeData.extraRides = 0);
    // A page this size is decoded on a background isolate: real time must
    // pass, not only the test clock.
    Future<void> settleReal() async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await pumpSearch(tester);
    await settleReal();
    expect(find.text('20+ résultats'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 25; i++) {
      await tester.drag(list, const Offset(0, -1500));
      await tester.pump(const Duration(milliseconds: 100));
      await settleReal();
    }
    // At the end: no spinner, no retry.
    expect(find.byKey(const Key('results_loading_more')), findsNothing);
    expect(find.byKey(const Key('results_retry_more')), findsNothing);
    // Back to the top: 45 extra rides and r1 (r2 is full), each one once.
    await tester.drag(list, const Offset(0, 100000));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('46 résultats'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('the place picker finds towns in any spelling', (tester) async {
    await pumpSearch(tester);
    await tester.tap(find.byKey(const Key('search_to')));
    await settle(tester);
    expect(find.byKey(const Key('place_any')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('place_search')), 'jerba');
    await tester.pump();
    expect(find.text('Djerba Houmt Souk'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('place_search')), 'sidi bouz');
    await tester.pump();
    expect(find.text('Sidi Bouzid (gouvernorat)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('place_tn-sidi-bouzid')));
    await settle(tester);
    expect(find.text('Sidi Bouzid (gouvernorat)'), findsOneWidget);

    // r1 goes to Sidi Bouzid, a town of that governorate.
    await tester.tap(find.byKey(const Key('search_submit')));
    await settle(tester);
    expect(card('r1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('search_to')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('place_search')), 'sfax');
    await tester.pump();
    await tester.tap(find.byKey(const Key('place_tn-sfax-sfax')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('search_submit')));
    await settle(tester);
    expect(card('r1'), findsNothing);
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a popular route is searched in one tap', (tester) async {
    await pumpSearch(tester);
    expect(find.text('Tunis – Sousse'), findsOneWidget);
    await tester.tap(find.byKey(const Key('popular_0')));
    await settle(tester);
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
    // The route is now on the search card.
    expect(
      find.descendant(
        of: find.byKey(const Key('search_to')),
        matching: find.text('Sousse'),
      ),
      findsOneWidget,
    );
    await leave(tester);
  });

  testWidgets("someone else's ride: Contact and Book; Book opens the sheet", (
    tester,
  ) async {
    await pumpSearch(tester);
    expect(inCard('r1', 'ride_contact'), findsOneWidget);
    expect(inCard('r1', 'ride_book'), findsOneWidget);
    await tester.ensureVisible(inCard('r1', 'ride_book'));
    await tester.pump();
    await tester.tap(inCard('r1', 'ride_book'));
    await settle(tester);
    expect(find.text('Réserver des places'), findsOneWidget);
    expect(find.byKey(const Key('booking_cash_reminder')), findsOneWidget);
    expect(textIn('booking_seats', '1'), findsOneWidget);
    // 1 to the 3 free seats; the total follows.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('booking_seats_plus')));
      await tester.pump();
    }
    expect(textIn('booking_seats', '3'), findsOneWidget);
    expect(textIn('booking_total', '36 DT'), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking_seats_minus')));
    await tester.pump();
    expect(textIn('booking_total', '24 DT'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('details: reloaded from the server, with seats and distance', (
    tester,
  ) async {
    final ride = Ride.fromJson(FakeData.rideOther);
    await pumpSearch(
      tester,
      home: RideDetailsScreen(rideId: 'r1', initial: ride),
    );
    expect(find.text('Détails du trajet'), findsOneWidget);
    expect(find.byKey(const Key('details_book')), findsOneWidget);
    expect(find.byKey(const Key('details_contact')), findsOneWidget);
    expect(find.text('À convenir avec le conducteur'), findsOneWidget);
    expect(find.text('3 places libres sur 3'), findsOneWidget);
    // The estimated road distance, as on Publish.
    expect(find.textContaining(RegExp(r'^Environ \d+ km$')), findsOneWidget);
    expect(find.text("Le conducteur n'a rien précisé."), findsOneWidget);
    expect(tester.takeException(), isNull);
    await leave(tester);
  });

  testWidgets('details: a ride gone from the server, with its conditions', (
    tester,
  ) async {
    final ride = Ride.fromJson({
      ...FakeData.rideOther,
      'id': 'gone',
      'meeting_point': 'Station Bab Saadoun',
      'has_ac': true,
      'luggage': 'large',
      'smoking_allowed': false,
    });
    await pumpSearch(
      tester,
      home: RideDetailsScreen(rideId: 'gone', initial: ride),
    );
    // The page says so and keeps what it knew; Book is off.
    expect(find.text("Ce trajet n'est plus disponible."), findsOneWidget);
    expect(find.text('Station Bab Saadoun'), findsOneWidget);
    expect(find.text('Climatisation'), findsOneWidget);
    expect(find.text('Grande valise'), findsOneWidget);
    expect(find.text('Non-fumeur'), findsOneWidget);
    final book = tester.widget<AppButton>(
      find.byKey(const Key('details_book')),
    );
    expect(book.onPressed, isNull);
    await leave(tester);
  });

  testWidgets("details of one's own ride: Messages, never Book", (
    tester,
  ) async {
    final ride = Ride.fromJson(FakeData.rideMine);
    await pumpSearch(
      tester,
      home: RideDetailsScreen(rideId: 'r2', initial: ride),
    );
    expect(find.byKey(const Key('details_messages')), findsOneWidget);
    expect(find.byKey(const Key('details_book')), findsNothing);
    expect(find.text("C'est votre trajet."), findsOneWidget);
    await leave(tester);
  });
}
