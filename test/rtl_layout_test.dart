// Every screen, in Arabic on a 320 dp wide phone, lays out right to
// left with no overflow (an overflow fails the test) and shows no French or
// English. Screens run against the fake backend in
// support/fake_backend.dart, so lists show sample rides, bookings and
// conversations.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/legal.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/models/ride.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/booking_requests_screen.dart';
import 'package:sure_seat/screens/chat_screen.dart';
import 'package:sure_seat/screens/edit_profile_screen.dart';
import 'package:sure_seat/screens/find_ride_screen.dart';
import 'package:sure_seat/screens/inbox_screen.dart';
import 'package:sure_seat/screens/login_screen.dart';
import 'package:sure_seat/screens/my_history_screen.dart';
import 'package:sure_seat/screens/my_rides_screen.dart';
import 'package:sure_seat/screens/offer_ride_screen.dart';
import 'package:sure_seat/screens/profile_screen.dart';
import 'package:sure_seat/screens/register_screen.dart';
import 'package:sure_seat/screens/ride_conversations_screen.dart';
import 'package:sure_seat/screens/ride_details_screen.dart';
import 'package:sure_seat/screens/settings_screen.dart';
import 'package:sure_seat/screens/trips_screen.dart';
import 'package:sure_seat/widgets/booking_sheet.dart';
import 'package:sure_seat/widgets/place_picker.dart';
import 'package:sure_seat/widgets/route_label.dart';

import 'support/fake_backend.dart';

void main() {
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
    auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: fakeSession(),
      signOutCall: () async {},
    );
  });

  tearDown(() => auth.dispose());

  Widget app(Widget home, Locale locale) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AppStateProvider()),
      ChangeNotifierProvider<AuthController>.value(value: auth),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: locale,
      supportedLocales: appLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );

  /// Pumps [screen] in Arabic on a 320 x 640 dp phone and lets it load.
  Future<void> pumpArabic(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // An overflow is reported after the screen is gone, without its place:
    // print the place while the screen is still there.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      final lines = details.toString().split('\n');
      debugPrint(
        lines
            .where((l) => l.contains('overflowed') || l.contains('file:///'))
            .join(' | '),
      );
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    await tester.pumpWidget(app(screen, const Locale('ar', 'TN')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  /// No visible text keeps a Latin letter once the sample data (names,
  /// cities, which stay as typed) is taken out.
  void expectNoLatinText(WidgetTester tester) {
    // Latin letters; × and ÷ (U+00D7, U+00F7) are signs, not letters.
    final latin = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]');
    final leftovers = <String>[];
    final texts = tester.widgetList<RichText>(find.byType(RichText));
    expect(texts.length, greaterThan(1), reason: 'nothing to check');
    for (final w in texts) {
      final shown = w.text.toPlainText();
      var rest = shown;
      // Names, not words: the app, a sample e-mail, the towns' source and
      // its licence, the developer (Profile → Settings → About).
      for (final data in [
        ...FakeData.shownData,
        'SureSeat',
        'name@example.com',
        'GeoNames (CC BY 4.0)',
        Legal.developerName,
      ]) {
        rest = rest.replaceAll(data, '');
      }
      // First names (the Home greeting) are data as well.
      for (final word in FakeData.shownData.expand((d) => d.split(' '))) {
        rest = rest.replaceAll(word, '');
      }
      if (RegExp(r'^[A-Z]{0,2}$').hasMatch(rest.trim())) continue; // initials
      if (latin.hasMatch(rest)) leftovers.add(shown);
    }
    expect(leftovers, isEmpty, reason: 'untranslated text in Arabic');
  }

  void expectRtl(WidgetTester tester) {
    final scaffold = find.byType(Scaffold).first;
    expect(Directionality.of(tester.element(scaffold)), TextDirection.rtl);
  }

  /// The back arrow sits on the right, and points right, in Arabic.
  void expectBackOnTheRight(WidgetTester tester) {
    final back = find.byIcon(Icons.arrow_back_rounded).first;
    expect(tester.getCenter(back).dx, greaterThan(160));
  }

  /// Unmounts the screen, closes realtime (its join and leave timeouts run
  /// on the test clock) and lets every timer run out.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    final client = Supabase.instance.client;
    unawaited(client.removeAllChannels());
    await tester.pump(const Duration(minutes: 2));
    unawaited(client.realtime.disconnect());
    await tester.pump(const Duration(minutes: 2));
  }

  final screens = <String, (Widget Function(), {bool back})>{
    'Login': (() => const LoginScreen(), back: false),
    'Register': (() => const RegisterScreen(), back: true),
    'Search tab': (() => const FindRideScreen(), back: false),
    'Publish tab': (() => const OfferRideScreen(), back: false),
    'My trips, passenger': (() => const TripsScreen(), back: false),
    'My trips, driver': (() => const TripsScreen(driver: true), back: false),
    'Messages tab': (() => const InboxScreen(), back: false),
    'Profile tab': (() => const ProfileScreen(), back: false),
    'Settings': (() => const SettingsScreen(), back: false),
    // A pushed page: the app bar's back button appears only
    // over another page (here it is the only one).
    'Edit profile': (
      () => const EditProfileScreen(currentName: FakeData.meName),
      back: false,
    ),
    'Published rides': (
      () => const Scaffold(body: MyRidesScreen()),
      back: false,
    ),
    'Booking history': (
      () => const Scaffold(body: MyHistoryScreen()),
      back: false,
    ),
    'Booking requests': (() => const BookingRequestsScreen(), back: true),
    'Ride conversations': (
      () => RideConversationsScreen(
        rideId: 'r2',
        ride: Ride.fromJson(FakeData.rideMine),
      ),
      back: true,
    ),
    'Chat': (
      () => const ChatScreen(rideId: 'r1', passengerId: meId),
      back: true,
    ),
    'Ride details': (
      () => RideDetailsScreen(
        rideId: 'r1',
        initial: Ride.fromJson({
          ...FakeData.rideOther,
          'meeting_point': 'Bab Saadoun',
          'has_ac': true,
          'luggage': 'medium',
          'smoking_allowed': false,
          'pets_allowed': false,
          'max_two_back': true,
        }),
      ),
      // Pumped as the first page: no back arrow (the router gives one).
      back: false,
    ),
    "Ride details, one's own": (
      () => RideDetailsScreen(
        rideId: 'r2',
        initial: Ride.fromJson(FakeData.rideMine),
      ),
      back: false,
    ),
    'Booking sheet': (
      () =>
          Scaffold(body: BookingSheet(ride: Ride.fromJson(FakeData.rideOther))),
      back: false,
    ),
    'Place picker': (() => const Scaffold(body: PlacePicker()), back: false),
  };

  for (final MapEntry(key: name, value: (build, back: back))
      in screens.entries) {
    testWidgets('$name: right to left at 320 dp, no overflow, no French', (
      tester,
    ) async {
      await pumpArabic(tester, build());
      expectRtl(tester);
      expectNoLatinText(tester);
      if (back) expectBackOnTheRight(tester);
      await leave(tester);
    });
  }

  testWidgets('Offer a ride: Arabic validation messages fit at 320 dp', (
    tester,
  ) async {
    await pumpArabic(tester, const OfferRideScreen());
    await tester.tap(find.byKey(const Key('offer_next')));
    await tester.pump(const Duration(milliseconds: 500));
    expectNoLatinText(tester);
    await leave(tester);
  });

  testWidgets('the app: tab bar and Search, right to left at 320 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(locale: const Locale('ar')),
        child: SureSeatApp(authController: auth),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expectRtl(tester);
    expectNoLatinText(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    // Search is the first tab: on the right in Arabic.
    final search = tester.getCenter(find.byKey(const Key('nav_search')));
    final profile = tester.getCenter(find.byKey(const Key('nav_profile')));
    expect(search.dx, greaterThan(profile.dx));
    await leave(tester);
  });

  testWidgets('Search: the filter sheet fits at 320 dp', (tester) async {
    await pumpArabic(tester, const FindRideScreen());
    await tester.tap(find.byIcon(Icons.tune).first);
    await tester.pump(const Duration(seconds: 1));
    expectNoLatinText(tester);
    await leave(tester);
  });

  testWidgets('Search: prices, seats and counts read in Arabic', (
    tester,
  ) async {
    await pumpArabic(tester, const FindRideScreen());
    // 12 DT, with the amount kept left to right.
    expect(find.text('\u206612\u2069 د.ت'), findsOneWidget);
    expect(find.text('3 مقاعد'), findsOneWidget); // plural "few"
    expect(find.text('يومية'), findsOneWidget); // daily badge
    expect(find.text('نتيجة واحدة'), findsOneWidget); // r2 is full: 1 result
    // Town names come from the localities file, in Arabic.
    expect(find.text('بن عروس'), findsOneWidget);
    expect(find.text('سيدي بوزيد'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Place picker: Arabic search finds Djerba', (tester) async {
    await pumpArabic(tester, const Scaffold(body: PlacePicker()));
    await tester.enterText(find.byKey(const Key('place_search')), 'جربة');
    await tester.pump();
    expect(find.text('جربة حومة السوق'), findsOneWidget);
    expectNoLatinText(tester);
    await tester.enterText(find.byKey(const Key('place_search')), 'Djerba');
    await tester.pump();
    expect(find.text('جربة حومة السوق'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Publish: every step fits at 320 dp in Arabic', (tester) async {
    await pumpArabic(tester, const OfferRideScreen());
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> next() => tap(find.byKey(const Key('offer_next')));
    for (final (field, query, id) in [
      ('offer_from', 'تونس', 'tn-tunis-tunis'),
      ('offer_to', 'سوسة', 'tn-sousse-sousse'),
    ]) {
      await tap(find.byKey(Key(field)));
      await tester.enterText(find.byKey(const Key('place_search')), query);
      await tester.pump();
      await tap(find.byKey(Key('place_$id')));
    }
    expect(find.text('تونس'), findsOneWidget);
    expectNoLatinText(tester);
    await next();
    await tap(find.byKey(const Key('offer_day_tomorrow')));
    await tap(find.byKey(const Key('offer_time')));
    final ok = MaterialLocalizations.of(
      tester.element(find.byType(TimePickerDialog)),
    ).okButtonLabel;
    await tap(find.text(ok));
    expectNoLatinText(tester);
    for (var step = 3; step <= 7; step++) {
      await next();
      expect(find.byKey(const Key('offer_step')), findsOneWidget);
      expectNoLatinText(tester);
    }
    expect(find.byKey(const Key('offer_preview')), findsOneWidget);
    await leave(tester);
  });

  testWidgets('My trips: the booking timeline fits at 320 dp in Arabic', (
    tester,
  ) async {
    await pumpArabic(tester, const Scaffold(body: MyHistoryScreen()));
    expect(find.byKey(const Key('history_timeline')), findsOneWidget);
    expect(find.text('ألغاه السائق'), findsOneWidget);
    expectNoLatinText(tester);
    await leave(tester);
  });

  testWidgets('Published rides: a full ride says so', (tester) async {
    await pumpArabic(tester, const Scaffold(body: MyRidesScreen()));
    expect(find.text('مكتملة'), findsOneWidget); // 0 seats
    expect(find.text('\u20667\u2069 د.ت'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('a route arrow points right to left in Arabic only', (
    tester,
  ) async {
    Future<bool> mirrored(Locale locale) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: RouteLabel(from: 'Tunis', to: 'Sousse'),
          ),
          locale,
        ),
      );
      final icon = find.byIcon(Icons.arrow_forward_rounded);
      return find
          .descendant(of: icon, matching: find.byType(Transform))
          .evaluate()
          .isNotEmpty;
    }

    expect(await mirrored(const Locale('ar', 'TN')), isTrue);
    expect(await mirrored(const Locale('fr')), isFalse);
  });
}
