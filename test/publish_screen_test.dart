// Publish in steps on the fake backend, and the rules behind it:
// two different towns, a departure at least 15 minutes ahead, 1 to 8 seats,
// a price inside the cost-sharing range.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/core/pricing.dart';
import 'package:sure_seat/data/localities.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/models/ride_draft.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/offer_ride_screen.dart';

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

  group('pricing', () {
    test('Tunis–Sousse: 7.5 DT a seat, 4 to 11.5 allowed', () {
      final km = Localities.instance!.distanceKm(
        'tn-tunis-tunis',
        'tn-sousse-sousse',
      )!;
      final s = Pricing.suggested(km);
      expect(s, 7.5); // ~117 km in a line, ~146 km of road
      expect(Pricing.range(s), (4.0, 11.5));
    });

    test('steps of 0.5, a floor of 2 DT and a hard cap', () {
      expect(Pricing.roundToStep(7.24), 7.0);
      expect(Pricing.roundToStep(7.26), 7.5);
      expect(Pricing.suggested(3), 2.0); // a short hop
      expect(Pricing.range(2), (1.0, 3.0));
      expect(Pricing.suggested(5000), Pricing.hardMax);
      expect(Pricing.range(Pricing.hardMax).$2, Pricing.hardMax);
    });
  });

  group('RideDraft', () {
    test('same town, and a departure 15 minutes ahead at least', () {
      final now = DateTime(2026, 12, 5, 10, 0);
      final d = RideDraft()
        ..fromId = 'tn-sousse-sousse'
        ..toId = 'tn-sousse-sousse';
      expect(d.sameTown, isTrue);
      d
        ..day = DateTime(2026, 12, 5)
        ..hour = 10
        ..minute = 10;
      expect(d.isFuture(now), isFalse);
      d.minute = 15;
      expect(d.isFuture(now), isTrue);
    });

    test('the row: ids, names for the old build, no phone, no daily', () {
      final d = RideDraft()
        ..fromId = 'tn-nabeul-hammamet'
        ..toId = 'tn-sfax-sfax'
        ..day = DateTime(2026, 12, 5)
        ..hour = 8
        ..minute = 30
        ..seats = 2
        ..price = 9.5
        ..meetingPoint = '  Gare  ';
      final row = d.toRow(Localities.instance!, meId);
      expect(row['origin_id'], 'tn-nabeul-hammamet');
      expect(row['origin_gov'], 'tn-nabeul');
      expect(row['departure'], 'Hammamet');
      expect(row['destination_gov'], 'tn-sfax');
      expect(
        row['departure_at'],
        DateTime(2026, 12, 5, 8, 30).toUtc().toIso8601String(),
      );
      expect(row['seats_total'], 2);
      expect(row['price_tnd'], 9.5);
      expect(row['meeting_point'], 'Gare');
      expect(row['description'], isNull);
      expect(row['is_daily'], isFalse);
      expect(row.keys.where((k) => k.contains('phone')), isEmpty);
      // The database sets these from the rest.
      for (final key in ['available_seats', 'status', 'price', 'time']) {
        expect(row.containsKey(key), isFalse, reason: key);
      }
    });
  });

  Future<void> pump(WidgetTester tester, {DateTime Function()? now}) async {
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
          home: OfferRideScreen(now: now),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pump();
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

  Future<void> pickTown(
    WidgetTester tester,
    String field,
    String query,
    String id,
  ) async {
    await tap(tester, field);
    await tester.enterText(find.byKey(const Key('place_search')), query);
    await tester.pump();
    await tap(tester, 'place_$id');
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    unawaited(Supabase.instance.client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
  }

  Finder error(String text) => find.descendant(
    of: find.byKey(const Key('offer_error')),
    matching: find.text(text),
    matchRoot: true,
  );

  testWidgets('route: two towns, never the same one; no governorates', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Étape 1 sur 7'), findsOneWidget);
    await tap(tester, 'offer_next');
    expect(
      error("Choisissez la ville de départ et la ville d'arrivée."),
      findsOneWidget,
    );

    // The picker offers towns only: no governorate, no "any town".
    await tap(tester, 'offer_from');
    expect(find.byKey(const Key('place_any')), findsNothing);
    await tester.enterText(find.byKey(const Key('place_search')), 'sousse');
    await tester.pump();
    expect(find.byKey(const Key('place_tn-sousse')), findsNothing);
    await tap(tester, 'place_tn-sousse-sousse');
    await pickTown(tester, 'offer_to', 'sousse', 'tn-sousse-sousse');
    await tap(tester, 'offer_next');
    expect(
      error("Le départ et l'arrivée doivent être différents."),
      findsOneWidget,
    );
    expect(find.text('Étape 1 sur 7'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('when: a departure in the past is refused', (tester) async {
    // 23:30: the time picker offers 00:00, which is today's past.
    await pump(tester, now: () => DateTime(2026, 12, 5, 23, 30));
    await pickTown(tester, 'offer_from', 'tunis', 'tn-tunis-tunis');
    await pickTown(tester, 'offer_to', 'sousse', 'tn-sousse-sousse');
    await tap(tester, 'offer_next');
    expect(find.text('Étape 2 sur 7'), findsOneWidget);
    await tap(tester, 'offer_next');
    expect(error("Choisissez le jour et l'heure du départ."), findsOneWidget);
    await tap(tester, 'offer_day_today');
    await tap(tester, 'offer_time');
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tap(tester, 'offer_next');
    expect(
      error('Le départ doit être dans au moins 15 minutes.'),
      findsOneWidget,
    );
    await tap(tester, 'offer_day_tomorrow');
    await tap(tester, 'offer_next');
    expect(find.text('Étape 3 sur 7'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('every step, then the ride is published as the database '
      'expects', (tester) async {
    await pump(tester);
    await pickTown(tester, 'offer_from', 'tunis', 'tn-tunis-tunis');
    await pickTown(tester, 'offer_to', 'sousse', 'tn-sousse-sousse');
    await tester.enterText(
      find.byKey(const Key('offer_meeting')),
      'Bab Saadoun',
    );
    await tap(tester, 'offer_next');

    await tap(tester, 'offer_day_tomorrow');
    await tap(tester, 'offer_time');
    await tester.tap(find.text('OK'));
    await settle(tester);
    await tap(tester, 'offer_next');

    // Seats: 1 to 8.
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(const Key('offer_seats_plus')));
      await tester.pump();
    }
    expect(find.text('8'), findsOneWidget);
    await tap(tester, 'offer_seats_minus');
    await tap(tester, 'offer_next');

    // Price: the suggestion, and never above the range.
    expect(find.text('7,5 DT'), findsOneWidget);
    expect(find.textContaining('Entre 4 DT et 11,5 DT'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byKey(const Key('offer_price_plus')));
      await tester.pump();
    }
    expect(find.text('11,5 DT'), findsOneWidget);
    await tap(tester, 'offer_price_suggested');
    expect(find.text('7,5 DT'), findsOneWidget);
    await tap(tester, 'offer_price_plus');
    await tap(tester, 'offer_next');

    await tap(tester, 'offer_pref_ac');
    await tap(tester, 'offer_luggage_large');
    await tap(tester, 'offer_next');
    await tester.enterText(
      find.byKey(const Key('offer_description')),
      'Pause à Enfidha',
    );
    await tap(tester, 'offer_next');

    expect(find.text('Étape 7 sur 7'), findsOneWidget);
    expect(find.byKey(const Key('offer_preview')), findsOneWidget);
    expect(find.text('Bab Saadoun'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tap(tester, 'offer_next');
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('offer_success_trips')), findsOneWidget);

    final (table, row) = FakeData.writes.single;
    expect(table, 'rides');
    expect(row['origin_id'], 'tn-tunis-tunis');
    expect(row['destination_id'], 'tn-sousse-sousse');
    expect(row['seats_total'], 7);
    expect(row['price_tnd'], 8.0);
    expect(row['has_ac'], isTrue);
    expect(row['luggage'], 'large');
    expect(row['meeting_point'], 'Bab Saadoun');
    expect(row['description'], 'Pause à Enfidha');
    expect(
      DateTime.parse(row['departure_at'] as String).isAfter(DateTime.now()),
      isTrue,
    );
    await leave(tester);
  });
}
