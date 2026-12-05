import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';

void main() {
  testWidgets('signed out, the app opens on Login (native splash only)', (
    tester,
  ) async {
    // No Supabase in unit tests: a signed-out controller on an idle stream.
    final auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: null,
      signOutCall: () async {},
    );
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(),
        child: SureSeatApp(authController: auth),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('login_email')), findsOneWidget);
    expect(find.text('SureSeat'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('the app follows the device language, French otherwise', (
    tester,
  ) async {
    final auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: null,
      signOutCall: () async {},
    );
    addTearDown(auth.dispose);
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    Future<Locale> appLocale(List<Locale> device) async {
      tester.platformDispatcher.localesTestValue = device;
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AppStateProvider(),
          child: SureSeatApp(authController: auth),
        ),
      );
      await tester.pump();
      final locale = Localizations.localeOf(
        tester.element(find.byType(Scaffold).first),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
      return locale;
    }

    expect(
      await appLocale(const [Locale('ar', 'EG')]),
      const Locale('ar', 'TN'),
    );
    expect(await appLocale(const [Locale('en', 'GB')]), const Locale('en'));
    expect(await appLocale(const [Locale('de', 'DE')]), const Locale('fr'));
  });
}
