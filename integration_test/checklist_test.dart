// Integration test: the two-account checklist (docs/phone-checklist.md) plus
// the private conversations (0004) and the auth listener, run
// on a real device against the real Supabase project.
//
//   flutter test integration_test -d <device> --dart-define-from-file=env/dev.json
//
// Signs up two throwaway accounts (emails sureseat-test-app-*@example.com).
// It only books, chats on and cancels the ride that the test driver
// publishes, never anyone else's data. Both accounts delete
// themselves at the end through Profile → Settings → Delete my account (password
// again, confirmation), after the driver removes the test ride through the
// API (the app no longer deletes rides). The lifecycle steps are listed in
// docs/phone-checklist.md.
//
// Each test is one checklist step. They run in order and share the Supabase
// session, so a step can rely on the account the previous step left logged in.
//
// Navigation: the app opens on Search; the tabs are nav_search,
// nav_publish, nav_trips (Passenger: history; Driver: published rides and
// the booking requests), nav_messages and nav_profile. Ride cards show the
// driver's first name only, so the test finds its ride by id.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/data/localities.dart';
import 'package:sure_seat/l10n/app_localizations_fr.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/widgets/ride_list_item.dart';
import 'package:sure_seat/widgets/route_label.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

final _run = (DateTime.now().millisecondsSinceEpoch % 100000000).toString();
final _password = _randomPassword();
final _driver = _TestUser(
  'Test Driver $_run',
  'sureseat-test-app-driver-$_run@example.com',
);
final _passenger = _TestUser(
  'Test Passenger $_run',
  'sureseat-test-app-passenger-$_run@example.com',
);
final _renamed = 'Test Passenger $_run bis';
final _hello = 'Bonjour $_run';
final _reply = 'Réponse $_run';
final _meeting = 'Bab Saadoun $_run';

/// The test ride's id, read after step 03 publishes it.
String? _rideId;

/// The test ride's day (step 03 moves it to tomorrow).
DateTime? _rideDay;

/// The test ride, Tunis → Sousse, as shown on screen (an arrow icon, not the
/// "→" character), optionally followed by " · [detail]".
Finder _route({String? detail}) => find.byWidgetPredicate(
  (w) =>
      w is RouteLabel &&
      w.from == 'Tunis' &&
      w.to == 'Sousse' &&
      (detail == null || w.detail == detail),
);

/// A hung step (for example the phone screen went to sleep, so no frames are
/// drawn) fails after this delay instead of blocking the whole run.
const _stepTimeout = Timeout(Duration(minutes: 3));

void _step(String description, WidgetTesterCallback body) =>
    testWidgets(description, body, timeout: _stepTimeout);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (_url.isEmpty || _key.isEmpty) {
      fail('Run with --dart-define-from-file=env/dev.json');
    }
    // Keep the screen on while the test app is in front: with the screen off
    // no frames are drawn and every step would stall.
    await WakelockPlus.enable();
    await Supabase.initialize(url: _url, publishableKey: _key);
    await initFormats(); // as main() does
    await Localities.load();
    debugPrint('Test accounts: ${_driver.email}, ${_passenger.email}');
  });

  tearDownAll(WakelockPlus.disable);

  _step('01 app opens on the login screen', (tester) async {
    await _startApp(tester);
    if (_isLoggedIn()) await _signOut(tester); // an old session on the phone
    expect(find.byKey(const Key('login_email')), findsOneWidget);
  });

  _step('02 driver registers; Search greets them; Profile shows the name', (
    tester,
  ) async {
    await _startApp(tester);
    await _register(tester, _driver);
    await _waitFor(
      tester,
      find.text('Bonjour, Test'),
      'the Search greeting with the first name "Test"',
    );
    await _tap(tester, 'nav_profile');
    await _waitFor(
      tester,
      find.text(_driver.name),
      'the driver name on Profile',
    );
  });

  _step('03 driver publishes Tunis → Sousse, tomorrow, 1 seat, in steps', (
    tester,
  ) async {
    await _startApp(tester);
    await _tap(tester, 'nav_publish');
    // 1. Route, from the town picker, and a meeting point.
    for (final (field, query, id) in [
      ('offer_from', 'tunis', 'tn-tunis-tunis'),
      ('offer_to', 'sousse', 'tn-sousse-sousse'),
    ]) {
      await _tap(tester, field);
      await _waitFor(
        tester,
        find.byKey(const Key('place_search')),
        'the town picker',
      );
      await tester.enterText(find.byKey(const Key('place_search')), query);
      await tester.pump(const Duration(milliseconds: 300));
      await _tap(tester, 'place_$id');
    }
    await _type(tester, 'offer_meeting', _meeting);
    await _tap(tester, 'offer_next');
    // 2. Tomorrow, at the time picker's suggestion.
    await _tap(tester, 'offer_day_tomorrow');
    await _tap(tester, 'offer_time');
    await _waitFor(tester, find.text('OK'), 'the time picker');
    await tester.tap(find.text('OK'));
    await tester.pump(const Duration(milliseconds: 500));
    await _tap(tester, 'offer_next');
    // 3. One seat.
    await _tap(tester, 'offer_seats_minus');
    await _tap(tester, 'offer_seats_minus');
    expect(find.text('1 place disponible'), findsOneWidget);
    await _tap(tester, 'offer_next');
    // 4. The suggested price; 5. conditions; 6. a word; 7. review.
    expect(find.text('7,5 DT'), findsOneWidget);
    await _tap(tester, 'offer_next');
    await _tap(tester, 'offer_pref_ac');
    await _tap(tester, 'offer_next');
    await _type(tester, 'offer_description', 'Integration test $_run');
    await _tap(tester, 'offer_next');
    await _waitFor(
      tester,
      find.byKey(const Key('offer_preview')),
      'the review',
    );
    await _tap(tester, 'offer_next');
    await _waitFor(
      tester,
      find.byKey(const Key('offer_success_trips')),
      'the success dialog',
    );
    final client = Supabase.instance.client;
    final rows = await client
        .from('rides')
        .select('id, departure_at, origin_id, price_tnd, seats_total')
        .eq('driver_id', client.auth.currentUser!.id);
    final row = rows.single;
    _rideId = row['id'] as String;
    final at = DateTime.parse(row['departure_at'] as String).toLocal();
    _rideDay = DateTime(at.year, at.month, at.day);
    expect(row['origin_id'], 'tn-tunis-tunis');
    expect(row['seats_total'], 1);
    expect(row['price_tnd'], 7.5);
    // "See my trips" opens My trips on the driver side.
    await _tap(tester, 'offer_success_trips');
    await _rideCard(tester);
  });

  _step("04 the driver's own ride offers Messages, not Book", (tester) async {
    await _startApp(tester);
    final card = await _rideCard(tester);
    expect(
      find.descendant(of: card, matching: find.byKey(const Key('ride_book'))),
      findsNothing,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.byKey(const Key('ride_messages')),
      ),
      findsOneWidget,
    );
  });

  _step('05 driver signs out', (tester) async {
    await _startApp(tester);
    await _signOut(tester);
  });

  _step('06 passenger registers; Search greets them', (tester) async {
    await _startApp(tester);
    await _register(tester, _passenger);
    await _waitFor(
      tester,
      find.text('Bonjour, Test'),
      'the Search greeting with the first name "Test"',
    );
  });

  _step("07 passenger opens the ride's details and books from the sheet", (
    tester,
  ) async {
    await _startApp(tester);
    // Search finds the ride by town; Tunis and Sousse come from the
    // localities file.
    await _searchRoute(
      tester,
      'tunis',
      'tn-tunis-tunis',
      'sousse',
      'tn-sousse-sousse',
    );
    final card = await _rideCard(tester);
    await tester.tap(find.descendant(of: card, matching: find.text('Sousse')));
    await tester.pump(const Duration(milliseconds: 500));
    await _waitFor(
      tester,
      find.byKey(const Key('details_book')),
      'the ride details page',
    );
    expect(find.text('1 place libre sur 1'), findsOneWidget);
    expect(find.text(_meeting), findsOneWidget);
    expect(find.text('Climatisation'), findsOneWidget);
    await _tap(tester, 'details_book');
    await _waitFor(
      tester,
      find.byKey(const Key('booking_confirm')),
      'the booking sheet',
    );
    expect(find.byKey(const Key('booking_cash_reminder')), findsOneWidget);
    await _tap(tester, 'booking_confirm');
    await _waitFor(
      tester,
      find.textContaining('Demande envoyée pour le trajet de Tunis à Sousse'),
      'the request confirmation',
    );
  });

  _step('08 a second request on the same ride is refused in the sheet', (
    tester,
  ) async {
    await _startApp(tester);
    final card = await _rideCard(tester);
    await _tapIn(tester, card, 'ride_book');
    await _waitFor(
      tester,
      find.byKey(const Key('booking_confirm')),
      'the booking sheet',
    );
    await _tap(tester, 'booking_confirm');
    await _waitFor(
      tester,
      find.text('Vous avez déjà une demande en cours pour ce trajet.'),
      'the duplicate-request error',
    );
  });

  _step('09 passenger withdraws the request with a reason, then asks again', (
    tester,
  ) async {
    await _startApp(tester);
    await _tap(tester, 'nav_trips');
    await _waitFor(
      tester,
      find.byKey(const Key('history_timeline')),
      'the request in My trips',
    );
    await _tap(tester, 'history_cancel');
    await _tap(tester, 'cancel_preset_0');
    await _tap(tester, 'cancel_confirm');
    await _waitFor(
      tester,
      find.text('Réservation annulée.'),
      'the cancellation confirmation',
    );
    await _waitFor(
      tester,
      find.text('Annulé par vous'),
      'the cancelled booking',
    );
    expect(find.text('Raison : Changement de programme'), findsOneWidget);
    await _restartApp(tester);
    final card = await _rideCard(tester);
    await _tapIn(tester, card, 'ride_book');
    await _waitFor(
      tester,
      find.byKey(const Key('booking_confirm')),
      'the booking sheet',
    );
    await _tap(tester, 'booking_confirm');
    await _waitFor(
      tester,
      find.textContaining('Demande envoyée pour le trajet de Tunis à Sousse'),
      'the new request confirmation',
    );
  });

  _step('10 My trips (Passenger) shows the request; its shortcut opens a '
      'private thread', (tester) async {
    await _startApp(tester);
    await _tap(tester, 'nav_trips');
    await _waitFor(
      tester,
      find.byKey(const Key('history_timeline')),
      'the new request in My trips',
    );
    expect(find.text('En attente'), findsWidgets);
    // The upcoming request comes first, the withdrawn one under "Past".
    final contact = find.byKey(const Key('history_contact')).first;
    await tester.ensureVisible(contact);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(contact);
    await tester.pump(const Duration(milliseconds: 500));
    await _waitForChatWith(tester, _driver.name);
    await _waitFor(
      tester,
      find.text('Conversation privée'),
      'the empty private thread',
    );
  });

  _step('11 passenger writes to the driver from the ride card', (tester) async {
    await _startApp(tester);
    final card = await _rideCard(tester);
    await _tapIn(tester, card, 'ride_contact');
    await _waitForChatWith(tester, _driver.name);
    await _type(tester, 'chat_input', _hello);
    await _tap(tester, 'chat_send');
    await _waitFor(tester, find.text(_hello), 'the message in the thread');
  });

  _step("12 passenger's Messages tab shows the thread", (tester) async {
    await _startApp(tester);
    await _tap(tester, 'nav_messages');
    await _waitFor(tester, find.text(_driver.name), 'the thread in the inbox');
    // "Demain", or "Aujourd'hui" if the phone passed midnight since step 03.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(
      _route(detail: today == _rideDay ? "Aujourd'hui" : 'Demain'),
      findsOneWidget,
    );
    expect(find.text('Vous : $_hello'), findsOneWidget);
    expect(find.text('En attente'), findsOneWidget);
  });

  _step('13 passenger signs out, driver logs in', (tester) async {
    await _startApp(tester);
    await _signOut(tester);
    await _login(tester, _driver);
  });

  _step('14 Booking requests show the request; "Écrire" opens the thread', (
    tester,
  ) async {
    await _startApp(tester);
    await _openNotifications(tester);
    await _tap(tester, 'booking_write');
    await _waitForChatWith(tester, _passenger.name);
    await _waitFor(tester, find.text(_hello), "the passenger's message");
  });

  _step(
    '15 driver accepts; the request leaves Booking requests; 0 seats left',
    (tester) async {
      await _startApp(tester);
      await _openNotifications(tester);
      await _tap(tester, 'booking_accept');
      await _waitFor(
        tester,
        find.text('Réservation acceptée !'),
        'the acceptance confirmation',
      );
      await _waitGone(
        tester,
        find.textContaining(_passenger.name),
        'the accepted request in Booking requests',
      );
      await _restartApp(tester);
      // A full ride leaves Search; the driver sees it in My trips.
      await _waitFor(tester, find.textContaining('résultat'), 'the results');
      expect(
        find.byKey(ValueKey('ride_card_$_rideId')),
        findsNothing,
        reason: 'a full ride is not offered on Search',
      );
      await _tap(tester, 'nav_trips');
      await _tap(tester, 'trips_driver');
      final card = await _rideCard(tester);
      expect(
        find.descendant(of: card, matching: find.text('Complet')),
        findsOneWidget,
        reason: 'the ride card should show the ride is full',
      );
    },
  );

  _step("16 driver opens the ride's messages and replies", (tester) async {
    await _startApp(tester);
    await _tap(tester, 'nav_trips');
    await _tap(tester, 'trips_driver');
    final card = await _rideCard(tester);
    await _tapIn(tester, card, 'ride_messages');
    await _waitFor(
      tester,
      find.text(_passenger.name),
      "the passenger's thread in the ride's messages",
    );
    await tester.tap(find.text(_passenger.name));
    await tester.pump(const Duration(milliseconds: 500));
    await _waitForChatWith(tester, _passenger.name);
    await _waitFor(tester, find.text(_hello), "the passenger's message");
    await _type(tester, 'chat_input', _reply);
    await _tap(tester, 'chat_send');
    await _waitFor(tester, find.text(_reply), 'the reply in the thread');
  });

  _step("17 driver's Messages tab shows the thread with the reply", (
    tester,
  ) async {
    await _startApp(tester);
    await _tap(tester, 'nav_messages');
    await _waitFor(
      tester,
      find.text(_passenger.name),
      'the thread in the inbox',
    );
    expect(find.text('Vous : $_reply'), findsOneWidget);
    expect(find.text('Accepté'), findsOneWidget);
  });

  _step('18 driver cancels the ride with a reason (My trips, Driver, '
      '1 thread); it stays, under Past', (tester) async {
    await _startApp(tester);
    await _tap(tester, 'nav_trips');
    await _tap(tester, 'trips_driver');
    var card = await _rideCard(tester);
    await _waitFor(
      tester,
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.key == const Key('ride_messages_count') &&
            w.data == '1',
      ),
      'the "1 thread" badge',
    );
    await _tapIn(tester, card, 'my_ride_cancel');
    await _tap(tester, 'cancel_confirm');
    await _waitFor(
      tester,
      find.text('Choisissez une raison.'),
      'the required reason',
    );
    await _tap(tester, 'cancel_preset_1');
    await _tap(tester, 'cancel_confirm');
    await _waitFor(
      tester,
      find.text('Trajet annulé.'),
      'the cancellation confirmation',
    );
    card = await _rideCard(tester);
    await _waitFor(
      tester,
      find.descendant(
        of: card,
        matching: find.byKey(const Key('ride_state_cancelled')),
      ),
      'the cancelled badge',
    );
    expect(
      find.descendant(
        of: card,
        matching: find.byKey(const Key('my_ride_cancel')),
      ),
      findsNothing,
    );
  });

  _step('19 the passenger sees the ride cancelled by the driver, with the '
      'reason; the thread stays', (tester) async {
    await _startApp(tester);
    await _signOut(tester);
    await _login(tester, _passenger);
    await _tap(tester, 'nav_trips');
    await _waitFor(
      tester,
      find.text('Annulé par le conducteur'),
      "the driver's cancellation in My trips",
    );
    // Preset 1 of the driver's reasons is car_breakdown (cancel_sheet.dart);
    // its label comes from the French texts, so a wording change can't
    // break the step.
    final fr = AppLocalizationsFr();
    expect(
      find.text(fr.cancelReasonShown(fr.reasonCarBreakdown)),
      findsOneWidget,
    );
    expect(find.byKey(const Key('history_cancel')), findsNothing);
    await _restartApp(tester);
    await _tap(tester, 'nav_messages');
    await _waitFor(tester, find.text(_driver.name), 'the thread in the inbox');
  });

  _step('20 passenger renames themself', (tester) async {
    await _startApp(tester);
    await _tap(tester, 'nav_profile');
    await _tap(tester, 'profile_edit');
    await _type(tester, 'edit_profile_name', _renamed);
    await _tap(tester, 'edit_profile_save');
    await _waitFor(tester, find.text(_renamed), 'the new name on Profile');
  });

  _step('21 a session ended outside the UI returns to Login from any screen', (
    tester,
  ) async {
    await _startApp(tester);
    await _tap(tester, 'nav_trips');
    await _waitFor(
      tester,
      find.byKey(const Key('history_section_past')),
      'My trips, passenger',
    );
    // Not the sign-out button: Supabase ends the session directly, as when a
    // session expires or is revoked. AuthController must take the app back.
    await Supabase.instance.client.auth.signOut();
    await _waitFor(
      tester,
      find.byKey(const Key('login_email')),
      'the login screen after the session ended',
    );
    // My trips stays under Login until the fade into Login ends, then every
    // tab is gone.
    await _waitGone(
      tester,
      find.byKey(const Key('history_section_past')),
      'My trips under the login screen',
      seconds: 5,
    );
  });

  _step('22 passenger deletes their account (password again, confirm)', (
    tester,
  ) async {
    await _startApp(tester);
    if (!_isLoggedIn()) await _login(tester, _passenger);
    await _deleteAccount(tester);
  });

  _step('23 driver removes the test ride, then deletes their account', (
    tester,
  ) async {
    await _startApp(tester);
    if (_isLoggedIn()) await _signOut(tester);
    await _login(tester, _driver);
    // The ride would stay without a driver: remove it (bookings cascade).
    if (_rideId != null) {
      await Supabase.instance.client.from('rides').delete().eq('id', _rideId!);
    }
    await _deleteAccount(tester);
    // Signing in again is refused: the account is gone.
    await _type(tester, 'login_email', _driver.email);
    await _type(tester, 'login_password', _password);
    await _tap(tester, 'login_submit');
    await _waitFor(
      tester,
      find.byKey(const Key('login_email')),
      'still on Login after a sign-in to a deleted account',
    );
    expect(_isLoggedIn(), isFalse);
  });

  // The shared demo account (DEMO_EMAIL / DEMO_PASSWORD from
  // env/dev.json). Only signs in, looks and signs out: nothing is written.
  _step(
    '24 "Essayer la démo" opens the demo: banner, rides, no Delete account',
    (tester) async {
      await _startApp(tester);
      if (_isLoggedIn()) await _signOut(tester);
      await _tap(tester, 'login_try_demo');
      await _waitFor(
        tester,
        find.byKey(const Key('demo_banner')),
        'the demo banner',
        seconds: 30,
      );
      // Any card. Earlier steps leave recent searches above the list, so the
      // first card may not be built yet: swipe up a little at a time (a
      // scroll-to helper would refuse two cards at once).
      final cards = find.byType(RideListItem);
      final page = find.byWidgetPredicate(
        (w) =>
            w is Scrollable &&
            axisDirectionToAxis(w.axisDirection) == Axis.vertical,
      );
      final end = DateTime.now().add(const Duration(seconds: 30));
      while (cards.evaluate().isEmpty && DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(seconds: 1));
        if (cards.evaluate().isEmpty && page.evaluate().isNotEmpty) {
          await tester.drag(page.first, const Offset(0, -250));
          await tester.pump(const Duration(milliseconds: 500));
        }
      }
      expect(cards, findsWidgets, reason: 'a demo ride in Search');
      await _tap(tester, 'nav_profile');
      await _tap(tester, 'profile_settings');
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('settings_delete_account')), findsNothing);
      expect(find.byKey(const Key('demo_banner')), findsOneWidget);
      // Android's back (Settings has the app's own top bar, which pageBack()
      // doesn't know): back to Profile.
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const Key('profile_sign_out')),
        findsOneWidget,
        reason: 'back on Profile',
      );
      await _signOut(tester);
      expect(find.byKey(const Key('demo_banner')), findsNothing);
    },
  );

  _step('25 the phone is left logged out', (tester) async {
    await _startApp(tester);
    if (_isLoggedIn()) await _signOut(tester);
  });
}

// ── Flows ────────────────────────────────────────────────────────────────────

/// Search: picks [from] and [to] in the town picker by typing, then Search.
Future<void> _searchRoute(
  WidgetTester tester,
  String fromQuery,
  String fromId,
  String toQuery,
  String toId,
) async {
  for (final (field, query, id) in [
    ('search_from', fromQuery, fromId),
    ('search_to', toQuery, toId),
  ]) {
    await _tap(tester, field);
    await _waitFor(
      tester,
      find.byKey(const Key('place_search')),
      'the town picker',
    );
    await tester.enterText(find.byKey(const Key('place_search')), query);
    await tester.pump(const Duration(milliseconds: 300));
    await _tap(tester, 'place_$id');
    await tester.pump(const Duration(milliseconds: 500));
  }
  await _tap(tester, 'search_submit');
}

Future<void> _register(WidgetTester tester, _TestUser user) async {
  await _tap(tester, 'login_go_register');
  await _type(tester, 'register_name', user.name);
  await _type(tester, 'register_email', user.email);
  await _type(tester, 'register_password', _password);
  await _type(tester, 'register_confirm', _password);
  await _tap(tester, 'register_adult');
  await _tap(tester, 'register_terms');
  await _tap(tester, 'register_submit');
  await _waitFor(
    tester,
    find.byKey(const Key('nav_profile')),
    'Home after sign-up',
    seconds: 30,
  );
}

Future<void> _login(WidgetTester tester, _TestUser user) async {
  await _type(tester, 'login_email', user.email);
  await _type(tester, 'login_password', _password);
  await _tap(tester, 'login_submit');
  await _waitFor(
    tester,
    find.byKey(const Key('nav_profile')),
    'Home after login',
    seconds: 30,
  );
}

/// Profile → Settings → Delete my account: password, Delete, confirm; back on Login.
Future<void> _deleteAccount(WidgetTester tester) async {
  await _tap(tester, 'nav_profile');
  await _tap(tester, 'profile_settings');
  await _tap(tester, 'settings_delete_account');
  await _type(tester, 'delete_account_password', _password);
  await _tap(tester, 'delete_account_submit');
  await _tap(tester, 'delete_account_confirm');
  await _waitFor(
    tester,
    find.byKey(const Key('login_email')),
    'the login screen after the deletion',
    seconds: 30,
  );
}

Future<void> _signOut(WidgetTester tester) async {
  await _tap(tester, 'nav_profile');
  await _tap(tester, 'profile_sign_out');
  await _tap(tester, 'sign_out_confirm');
  await _waitFor(
    tester,
    find.byKey(const Key('login_email')),
    'the login screen after sign-out',
  );
}

/// My trips, driver side, then Booking requests.
Future<void> _openNotifications(WidgetTester tester) async {
  await _tap(tester, 'nav_trips');
  await _tap(tester, 'trips_driver');
  await _tap(tester, 'trips_requests');
  await _waitFor(
    tester,
    find.textContaining(_passenger.name),
    "the passenger's request with their name",
  );
}

/// Waits until the chat screen shows [name] as the other person.
Future<void> _waitForChatWith(WidgetTester tester, String name) => _waitFor(
  tester,
  find.byWidgetPredicate(
    (w) => w is Text && w.key == const Key('chat_title') && w.data == name,
  ),
  'the chat with $name',
);

// ── App lifecycle ────────────────────────────────────────────────────────────

Future<void> _startApp(WidgetTester tester) async {
  // In French whatever the phone's language: the steps read French texts.
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => AppStateProvider(locale: const Locale('fr')),
      child: const SureSeatApp(),
    ),
  );
  await _waitFor(
    tester,
    find.byWidgetPredicate(
      (w) =>
          w.key == const Key('login_email') ||
          w.key == const Key('nav_profile'),
    ),
    'the login screen or Home after the splash',
    seconds: 30,
  );
}

Future<void> _restartApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 300));
  await _startApp(tester);
}

bool _isLoggedIn() =>
    find.byKey(const Key('nav_profile')).evaluate().isNotEmpty;

// ── Finders and actions ──────────────────────────────────────────────────────

/// The test ride's card on the visible list (Search, or My trips on the
/// driver side), scrolled into view.
Future<Finder> _rideCard(WidgetTester tester) async {
  expect(_rideId, isNotNull, reason: 'step 03 publishes the test ride');
  final card = find.byKey(ValueKey('ride_card_$_rideId'));
  await _reveal(tester, card, 'the test ride card');
  await tester.ensureVisible(card);
  await tester.pump(const Duration(milliseconds: 300));
  expect(card, findsOneWidget, reason: 'one card for the test ride');
  return card;
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder,
  String what, {
  int seconds = 20,
}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out after ${seconds}s waiting for $what');
}

Future<void> _waitGone(
  WidgetTester tester,
  Finder finder,
  String what, {
  int seconds = 20,
}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isEmpty) return;
  }
  fail('Timed out after ${seconds}s waiting for $what to disappear');
}

/// Waits for [finder]; if it is still not built after a few seconds, scrolls
/// the page down until it is. Lazily built lists (Search's results) only
/// build what is near the viewport, so a target further down does not exist
/// yet.
Future<void> _reveal(WidgetTester tester, Finder finder, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 4));
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  final page = find.byWidgetPredicate(
    (w) =>
        w is Scrollable &&
        axisDirectionToAxis(w.axisDirection) == Axis.vertical,
  );
  if (page.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: page.first,
      maxScrolls: 40,
    );
  }
  await _waitFor(tester, finder, what);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await _reveal(tester, finder, 'widget "$key"');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapIn(WidgetTester tester, Finder parent, String key) async {
  final finder = find.descendant(of: parent, matching: find.byKey(Key(key)));
  await _waitFor(tester, finder, '"$key" in the ride card');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(Key(key));
  await _reveal(tester, finder, 'field "$key"');
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.enterText(finder, text);
  await tester.pump(const Duration(milliseconds: 200));
  FocusManager.instance.primaryFocus?.unfocus(); // also closes autocomplete
  await tester.pump(const Duration(milliseconds: 300));
}

// ── Data ─────────────────────────────────────────────────────────────────────

class _TestUser {
  const _TestUser(this.name, this.email);
  final String name;
  final String email;
}

String _randomPassword() {
  const chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = Random.secure();
  final body = List.generate(
    20,
    (_) => chars[rnd.nextInt(chars.length)],
  ).join();
  return '${body}aA9!';
}
