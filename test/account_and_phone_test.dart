// Account features on the fake backend: the private phone (Edit profile, Call and
// WhatsApp after acceptance on both sides), the sign-up rules,
// Delete account and Download my data.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/app_error.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/core/legal.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/l10n/app_localizations_fr.dart';
import 'package:sure_seat/models/ride.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/delete_account_screen.dart';
import 'package:sure_seat/screens/edit_profile_screen.dart';
import 'package:sure_seat/screens/my_history_screen.dart';
import 'package:sure_seat/screens/register_screen.dart';
import 'package:sure_seat/screens/ride_details_screen.dart';
import 'package:sure_seat/services/contact_service.dart';
import 'package:sure_seat/widgets/data_export.dart';

import 'support/fake_backend.dart';

void main() {
  final fr = AppLocalizationsFr();
  late AuthController auth;
  late int signOuts;

  setUpAll(() async {
    Log.sink = (_) {};
    await initFakeSupabase();
    await initFormats();
  });

  setUp(() {
    signOuts = 0;
    auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: fakeSession(),
      signOutCall: () async => signOuts++,
    );
    FakeData.writes.clear();
    FakeData.signIns = 0;
  });

  tearDown(() {
    auth.dispose();
    FakeData.overrides = {};
    FakeData.rpcAnswers = {};
    FakeData.rpcErrors = {};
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

  /// [page] pushed over a blank home, so it can pop.
  Future<void> pumpPushed(WidgetTester tester, Widget page) =>
      pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open'),
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<bool>(builder: (_) => page)),
                child: const SizedBox.square(dimension: 40),
              ),
            ),
          ),
        ),
      ).then((_) async {
        await tester.tap(find.byKey(const Key('open')));
        await settle(tester);
      });

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Edit profile's Save sits at the end of a long form. The field just
  /// typed in keeps its caret on screen, which scrolls back up: close the
  /// keyboard first, as a user would, then scroll to Save.
  Future<void> saveProfile(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    final save = find.byKey(const Key('edit_profile_save'));
    await tester.ensureVisible(save);
    await settle(tester);
    await tester.tap(save);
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

  group('phone numbers', () {
    test('a Tunisian mobile typed in any usual way is normalized', () {
      for (final typed in [
        '22123456',
        '22 123 456',
        '22-123-456',
        '+216 22 123 456',
        '00216 22123456',
        '216-22-123-456',
        '٢٢١٢٣٤٥٦',
      ]) {
        expect(normalizePhone(typed), '+21622123456', reason: typed);
      }
      expect(normalizePhone('98 765 432'), '+21698765432');
      expect(normalizePhone('41 000 000'), '+21641000000');
      expect(normalizePhone('51 000 000'), '+21651000000');
    });

    test('landlines, short, long and foreign numbers are refused', () {
      for (final typed in [
        '71 123 456', // Tunis landline
        '3 1234567',
        '2212345',
        '221234567',
        '+33 6 12 34 56 78',
        '',
        'abc',
      ]) {
        expect(normalizePhone(typed), isNull, reason: typed);
      }
    });

    test('display and links', () {
      expect(formatPhone('+21622123456'), '+216 22 123 456');
      expect(callUri('+21622123456').toString(), 'tel:+21622123456');
      expect(
        whatsAppUri('+21622123456').toString(),
        'https://wa.me/21622123456',
      );
    });
  });

  test('password rule: 8 characters with letters and digits', () {
    expect(isStrongPassword('abcd1234'), isTrue);
    expect(isStrongPassword('Motdepasse2026'), isTrue);
    expect(isStrongPassword('abc1234'), isFalse); // 7
    expect(isStrongPassword('abcdefgh'), isFalse); // no digit
    expect(isStrongPassword('12345678'), isFalse); // no letter
  });

  test(
    '0006/0007 error codes: SS006 rate limit, SS007 sign in, SS008 banned',
    () {
      final limit = AppException.from(
        const PostgrestException(message: 'rate_limited', code: 'SS006'),
      );
      expect(limit.kind, AppErrorKind.rateLimited);
      final reauth = AppException.from(
        const PostgrestException(message: 'reauth_required', code: 'SS007'),
      );
      expect(reauth.kind, AppErrorKind.permission);
      expect(reauth.code, 'SS007');
      final banned = AppException.from(
        const PostgrestException(message: 'account_banned', code: 'SS008'),
      );
      expect(banned.kind, AppErrorKind.permission);
    },
  );

  testWidgets('Edit profile shows the saved number and saves a new one', (
    tester,
  ) async {
    FakeData.overrides = {
      'user_contacts': [
        {'user_id': meId, 'phone': '+21622123456'},
      ],
    };
    await pumpPushed(
      tester,
      const EditProfileScreen(currentName: FakeData.meName),
    );
    final field = find.byKey(const Key('edit_profile_phone'));
    expect(
      find.descendant(of: field, matching: find.text('+216 22 123 456')),
      findsOneWidget,
    );

    await tester.enterText(
      find.descendant(of: field, matching: find.byType(EditableText)),
      '71 123 456',
    );
    await saveProfile(tester);
    expect(find.text(fr.phoneInvalid), findsOneWidget);
    expect(writesTo('user_contacts'), isEmpty);

    await tester.enterText(
      find.descendant(of: field, matching: find.byType(EditableText)),
      '98 765 432',
    );
    await saveProfile(tester);
    expect(writesTo('user_contacts'), [
      {'user_id': meId, 'phone': '+21698765432'},
    ]);
    await leave(tester);
  });

  testWidgets('Edit profile: an unchanged number is not written again', (
    tester,
  ) async {
    FakeData.overrides = {
      'user_contacts': [
        {'user_id': meId, 'phone': '+21622123456'},
      ],
    };
    await pumpPushed(
      tester,
      const EditProfileScreen(currentName: FakeData.meName),
    );
    await saveProfile(tester);
    expect(writesTo('user_contacts'), isEmpty);
    await leave(tester);
  });

  testWidgets("passenger: the driver's number once accepted", (tester) async {
    final booking = {
      ...FakeData.tables()['bookings']!.firstWhere((b) => b['id'] == 'b1'),
      'status': 'accepted',
    };
    FakeData.overrides = {
      'bookings': [booking],
      'ride_contacts': [
        {'user_id': driverId, 'phone': '+21622123456'},
      ],
    };
    await pump(tester, const Scaffold(body: MyHistoryScreen()));
    expect(find.byKey(const Key('phone_call')), findsOneWidget);
    expect(find.byKey(const Key('phone_whatsapp')), findsOneWidget);
    expect(find.text('+216 22 123 456'), findsOneWidget);
    expect(writesTo('ride_contacts'), [
      {'p_ride_id': 'r1'},
    ]);
    await leave(tester);
  });

  testWidgets('passenger: no number while the request is pending', (
    tester,
  ) async {
    FakeData.overrides = {
      'ride_contacts': [
        {'user_id': driverId, 'phone': '+21622123456'},
      ],
    };
    await pump(tester, const Scaffold(body: MyHistoryScreen()));
    expect(find.byKey(const Key('phone_call')), findsNothing);
    expect(writesTo('ride_contacts'), isEmpty);
    await leave(tester);
  });

  testWidgets("driver: an accepted passenger's number on the ride page", (
    tester,
  ) async {
    final booking = {
      ...FakeData.tables()['bookings']!.firstWhere((b) => b['id'] == 'b2'),
      'status': 'accepted',
    };
    FakeData.overrides = {
      'bookings': [booking],
      'ride_contacts': [
        {'user_id': passengerId, 'phone': '+21698765432'},
      ],
    };
    await pump(
      tester,
      RideDetailsScreen(
        rideId: 'r2',
        initial: Ride.fromJson(FakeData.rideMine),
      ),
    );
    expect(find.byKey(const Key('passenger_phone')), findsOneWidget);
    expect(find.text('+216 98 765 432'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('driver: no number for a passenger who gave none', (
    tester,
  ) async {
    final booking = {
      ...FakeData.tables()['bookings']!.firstWhere((b) => b['id'] == 'b2'),
      'status': 'accepted',
    };
    FakeData.overrides = {
      'bookings': [booking],
      'ride_contacts': [],
    };
    await pump(
      tester,
      RideDetailsScreen(
        rideId: 'r2',
        initial: Ride.fromJson(FakeData.rideMine),
      ),
    );
    expect(find.byKey(const Key('passenger_phone')), findsNothing);
    expect(find.byKey(const Key('passenger_write')), findsOneWidget);
    await leave(tester);
  });

  group('sign-up rules', () {
    Future<void> fill(WidgetTester tester, String password) async {
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('register_name')),
          matching: find.byType(EditableText),
        ),
        'Test Person',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('register_email')),
          matching: find.byType(EditableText),
        ),
        'person@example.com',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('register_password')),
          matching: find.byType(EditableText),
        ),
        password,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('register_confirm')),
          matching: find.byType(EditableText),
        ),
        password,
      );
    }

    testWidgets('a weak password and a missing 18+ box are refused', (
      tester,
    ) async {
      await pump(tester, const RegisterScreen());
      await fill(tester, 'abcdefgh');
      await tap(tester, 'register_terms');
      await tap(tester, 'register_submit');
      expect(find.text(fr.passwordRule), findsWidgets);
      expect(find.text(fr.adultRequired), findsOneWidget);
      expect(writesTo('signup'), isEmpty);
      await leave(tester);
    });

    testWidgets('sign-up sends the terms version and the 18+ confirmation', (
      tester,
    ) async {
      await pump(tester, const RegisterScreen());
      await fill(tester, 'abcd1234');
      await tap(tester, 'register_adult');
      await tap(tester, 'register_terms');
      await tap(tester, 'register_submit');
      // Supabase Auth prepares the request with real async work.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await settle(tester);
      final signUps = writesTo('signup');
      expect(signUps, hasLength(1));
      expect(signUps.single['data'], {
        'full_name': 'Test Person',
        'terms_version': Legal.termsVersion,
        'adult_confirmed': true,
      });
      await leave(tester);
    });
  });

  group('Delete account', () {
    Future<void> typePassword(WidgetTester tester, String password) =>
        tester.enterText(
          find.descendant(
            of: find.byKey(const Key('delete_account_password')),
            matching: find.byType(EditableText),
          ),
          password,
        );

    testWidgets('a wrong password deletes nothing', (tester) async {
      FakeData.rpcAnswers = {'delete_my_account': null};
      await pumpPushed(tester, const DeleteAccountScreen());
      await typePassword(tester, FakeData.wrongPassword);
      await tap(tester, 'delete_account_submit');
      await tap(tester, 'delete_account_confirm');
      expect(FakeData.signIns, 1);
      expect(find.text(fr.errorWrongPassword), findsOneWidget);
      expect(writesTo('delete_my_account'), isEmpty);
      expect(signOuts, 0);
      await leave(tester);
    });

    testWidgets('Cancel in the confirmation deletes nothing', (tester) async {
      FakeData.rpcAnswers = {'delete_my_account': null};
      await pumpPushed(tester, const DeleteAccountScreen());
      await typePassword(tester, 'abcd1234');
      await tap(tester, 'delete_account_submit');
      await tester.tap(find.text(fr.cancel));
      await settle(tester);
      expect(FakeData.signIns, 0);
      expect(writesTo('delete_my_account'), isEmpty);
      await leave(tester);
    });

    testWidgets('password, confirmation, deletion, then sign-out', (
      tester,
    ) async {
      FakeData.rpcAnswers = {'delete_my_account': null};
      await pumpPushed(tester, const DeleteAccountScreen());
      await typePassword(tester, 'abcd1234');
      await tap(tester, 'delete_account_submit');
      await tap(tester, 'delete_account_confirm');
      expect(FakeData.signIns, 1);
      expect(writesTo('delete_my_account'), hasLength(1));
      expect(signOuts, 1);
      expect(find.text(fr.deleteAccountDone), findsOneWidget);
      await leave(tester);
    });

    testWidgets('SS007 (sign-in too old) asks for the password again', (
      tester,
    ) async {
      FakeData.rpcErrors = {
        'delete_my_account': (
          400,
          {'code': 'SS007', 'message': 'reauth_required'},
        ),
      };
      await pumpPushed(tester, const DeleteAccountScreen());
      await typePassword(tester, 'abcd1234');
      await tap(tester, 'delete_account_submit');
      await tap(tester, 'delete_account_confirm');
      expect(find.text(fr.deleteAccountReauth), findsOneWidget);
      expect(signOuts, 0);
      await leave(tester);
    });
  });

  testWidgets('Download my data shares one JSON file', (tester) async {
    final shared = <(XFile, String)>[];
    shareFile = (file, name) async => shared.add((file, name));
    addTearDown(() => shareFile = (file, name) async {});
    FakeData.rpcAnswers = {
      'export_my_data': {
        'format': 'sureseat-export-1',
        'profile': {'full_name': FakeData.meName},
      },
    };
    await pumpPushed(tester, const DeleteAccountScreen());
    await tap(tester, 'delete_account_export');
    expect(shared, hasLength(1));
    final (file, name) = shared.single;
    expect(name, matches(RegExp(r'^sureseat-data-\d{4}-\d{2}-\d{2}\.json$')));
    final data = jsonDecode(utf8.decode(await file.readAsBytes()));
    expect(data['format'], 'sureseat-export-1');
    expect(data['profile']['full_name'], FakeData.meName);
    await leave(tester);
  });
}
