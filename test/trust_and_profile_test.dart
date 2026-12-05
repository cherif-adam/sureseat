// Trust and profile (the 0007 fields) on the fake backend: report
// and block, the blocked-users list, where the ⋮ menu shows, and Edit
// profile's bio, car and private plate.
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
import 'package:sure_seat/l10n/app_localizations_fr.dart';
import 'package:sure_seat/models/ride.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/blocked_users_screen.dart';
import 'package:sure_seat/screens/edit_profile_screen.dart';
import 'package:sure_seat/screens/ride_details_screen.dart';
import 'package:sure_seat/services/avatar_service.dart';
import 'package:sure_seat/widgets/trust_actions.dart';

import 'support/fake_backend.dart';

void main() {
  final fr = AppLocalizationsFr();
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

  tearDown(() {
    auth.dispose();
    FakeData.overrides = {};
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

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
    await settle(tester);
  }

  /// A page with one button that runs [action].
  Widget launcher(Future<void> Function(BuildContext) action) => Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          key: const Key('go'),
          onPressed: () => action(context),
          child: const SizedBox.square(dimension: 40),
        ),
      ),
    ),
  );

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

  List<Map<String, dynamic>> writesTo(String name) => [
    for (final (n, body) in FakeData.writes)
      if (n == name) body,
  ];

  testWidgets('report: a reason is required, then the report is sent', (
    tester,
  ) async {
    await pump(
      tester,
      launcher(
        (context) => reportFlow(context, userId: driverId, rideId: 'r1'),
      ),
    );
    await tap(tester, find.byKey(const Key('go')));
    final send = find.byKey(const Key('report_send'));
    expect(tester.widget<AppButton>(send).onPressed, isNull);
    await tap(tester, find.byKey(const Key('report_reason_no_show')));
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('report_details')),
        matching: find.byType(EditableText),
      ),
      "  Pas venu à l'heure  ",
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tap(tester, send);
    expect(writesTo('reports'), [
      {
        'reported_user_id': driverId,
        'ride_id': 'r1',
        'reason': 'no_show',
        'details': "Pas venu à l'heure",
      },
    ]);
    expect(find.text(fr.reportSent), findsOneWidget);
    await leave(tester);
  });

  testWidgets('block: confirmed, then saved; Cancel saves nothing', (
    tester,
  ) async {
    var blocked = false;
    await pump(
      tester,
      launcher(
        (context) async => blocked = await blockFlow(
          context,
          userId: driverId,
          name: FakeData.driverName,
        ),
      ),
    );
    await tap(tester, find.byKey(const Key('go')));
    expect(
      find.text(fr.blockConfirmTitle(FakeData.driverName)),
      findsOneWidget,
    );
    await tap(tester, find.text(fr.cancel));
    expect(writesTo('blocks'), isEmpty);
    expect(blocked, isFalse);

    await tap(tester, find.byKey(const Key('go')));
    await tap(tester, find.byKey(const Key('block_confirm')));
    expect(writesTo('blocks'), [
      {'blocked_id': driverId},
    ]);
    expect(blocked, isTrue);
    expect(find.text(fr.blockDone(FakeData.driverName)), findsOneWidget);
    await leave(tester);
  });

  testWidgets('blocked users: listed with their names, then unblocked', (
    tester,
  ) async {
    FakeData.overrides = {
      'blocks': [
        {'blocked_id': driverId, 'created_at': '2026-11-20T10:00:00Z'},
      ],
    };
    await pump(tester, const BlockedUsersScreen());
    expect(find.text(FakeData.driverName), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('unblock_$driverId')));
    expect(find.text(FakeData.driverName), findsNothing);
    expect(find.text(fr.unblockDone), findsOneWidget);
    await leave(tester);
  });

  testWidgets('blocked users: an empty list says how to block', (tester) async {
    await pump(tester, const BlockedUsersScreen());
    expect(find.text(fr.blockedEmptyTitle), findsOneWidget);
    await leave(tester);
  });

  testWidgets("someone else's ride: Report and Block in the ⋮ menu", (
    tester,
  ) async {
    await pump(
      tester,
      RideDetailsScreen(
        rideId: 'r1',
        initial: Ride.fromJson(FakeData.rideOther),
      ),
    );
    final menu = find.byKey(const Key('trust_menu'));
    expect(menu, findsOneWidget);
    await tap(tester, menu);
    expect(find.byKey(const Key('trust_report')), findsOneWidget);
    expect(find.byKey(const Key('trust_block')), findsOneWidget);
    await leave(tester);
  });

  testWidgets("one's own ride: a menu on each passenger, none for oneself", (
    tester,
  ) async {
    await pump(
      tester,
      RideDetailsScreen(
        rideId: 'r2',
        initial: Ride.fromJson(FakeData.rideMine),
      ),
    );
    // b2 is the only booking on r2: one menu, on its row.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('passenger_b2')),
        matching: find.byKey(const Key('trust_menu')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('trust_menu')), findsOneWidget);
    await leave(tester);
  });

  testWidgets('Edit profile loads and saves the bio, car and private plate', (
    tester,
  ) async {
    FakeData.overrides = {
      'users': [
        {
          'id': meId,
          'full_name': FakeData.meName,
          'bio': 'Tunis–Sousse',
          'vehicle_model': 'Clio',
          'vehicle_colour': 'Bleue',
        },
      ],
    };
    await pump(
      tester,
      launcher(
        (context) => Navigator.of(context).push(
          MaterialPageRoute<bool>(
            builder: (_) =>
                const EditProfileScreen(currentName: FakeData.meName),
          ),
        ),
      ),
    );
    await tap(tester, find.byKey(const Key('go')));
    EditableText field(String key) => tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(EditableText),
      ),
    );
    expect(field('edit_profile_bio').controller.text, 'Tunis–Sousse');
    expect(field('edit_profile_car_model').controller.text, 'Clio');
    expect(field('edit_profile_car_colour').controller.text, 'Bleue');

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('edit_profile_plate')),
        matching: find.byType(EditableText),
      ),
      ' 123 TU 4567 ',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tap(tester, find.byKey(const Key('edit_profile_save')));
    expect(writesTo('vehicle_plates'), [
      {'user_id': meId, 'plate': '123 TU 4567'},
    ]);
    await leave(tester);
  });

  test('photo types: JPEG, PNG and WebP only', () {
    expect(AvatarService.typeOf('IMG_1.JPG'), 'image/jpeg');
    expect(AvatarService.typeOf('a.jpeg'), 'image/jpeg');
    expect(AvatarService.typeOf('a.png'), 'image/png');
    expect(AvatarService.typeOf('a.webp'), 'image/webp');
    expect(AvatarService.typeOf('a.heic'), isNull);
    expect(AvatarService.typeOf('a.gif'), isNull);
    // A reported type wins when the bucket accepts it.
    expect(AvatarService.typeOf('photo', reported: 'image/png'), 'image/png');
    expect(AvatarService.typeOf('photo', reported: 'image/gif'), isNull);
  });
}
