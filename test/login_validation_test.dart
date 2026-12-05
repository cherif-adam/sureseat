// Login's form checks: nothing reaches the backend until the e-mail and
// the password pass them.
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
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/screens/login_screen.dart';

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
      initialSession: null,
      signOutCall: () async {},
    );
    FakeData.signIns = 0;
  });

  tearDown(() => auth.dispose());

  Future<void> pumpLogin(WidgetTester tester) async {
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
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.byKey(const Key('login_submit'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('an empty form asks for both fields and signs nobody in', (
    tester,
  ) async {
    await pumpLogin(tester);
    await submit(tester);

    expect(find.text(fr.emailRequired), findsOneWidget);
    expect(find.text(fr.passwordRequired), findsOneWidget);
    expect(FakeData.signIns, 0);
  });

  testWidgets('a malformed e-mail and a short password are refused', (
    tester,
  ) async {
    await pumpLogin(tester);
    await tester.enterText(find.byKey(const Key('login_email')), 'sami.gmail');
    await tester.enterText(find.byKey(const Key('login_password')), '12345');
    await submit(tester);

    expect(find.text(fr.emailInvalid), findsOneWidget);
    expect(find.text(fr.minChars(6)), findsOneWidget);
    expect(find.text(fr.emailRequired), findsNothing);
    expect(FakeData.signIns, 0);
  });
}
