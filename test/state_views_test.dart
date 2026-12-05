import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/logger.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/auth_controller.dart';
import 'package:sure_seat/widgets/state_views.dart';

Session _session() => Session(
  accessToken: 't',
  tokenType: 'bearer',
  user: const User(
    id: 'u1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-11-17T00:00:00Z',
  ),
);

void main() {
  late AuthController auth;
  late List<bool> signOuts;

  setUp(() {
    Log.sink = (_) {};
    signOuts = [];
    auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: _session(),
      signOutCall: () async {},
    )..onSignedOut = signOuts.add;
  });

  tearDown(() => auth.dispose());

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Locale locale = const Locale('fr'),
  }) async {
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump();
  }

  ListStateView view({
    bool loading = false,
    Object? error,
    bool isEmpty = true,
    Future<void> Function()? onRefresh,
  }) => ListStateView(
    loading: loading,
    error: error,
    isEmpty: isEmpty,
    onRefresh: onRefresh ?? () async {},
    empty: const StateView.empty(
      icon: Icons.search_off_rounded,
      title: 'Aucun trajet trouvé',
    ),
    child: ListView(children: const [Text('ride 1')]),
  );

  testWidgets('offline never looks like "no rides"', (tester) async {
    var retries = 0;
    await pump(
      tester,
      view(
        error: const SocketException('Failed host lookup'),
        onRefresh: () async => retries++,
      ),
    );

    expect(find.byKey(const Key('state_offline')), findsOneWidget);
    expect(find.text('Vous êtes hors ligne'), findsOneWidget);
    expect(find.text('Aucun trajet trouvé'), findsNothing);

    await tester.tap(find.byKey(const Key('state_action')));
    await tester.pump();
    expect(retries, 1);
  });

  testWidgets('first load shows the skeleton, then the list', (tester) async {
    await pump(tester, view(loading: true));
    expect(find.byKey(const Key('state_loading')), findsOneWidget);
    expect(find.text('Aucun trajet trouvé'), findsNothing);

    await pump(tester, view(isEmpty: false));
    expect(find.text('ride 1'), findsOneWidget);
  });

  testWidgets('loaded and empty shows the empty state', (tester) async {
    await pump(tester, view());
    expect(find.text('Aucun trajet trouvé'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the data under a banner', (tester) async {
    await pump(
      tester,
      view(isEmpty: false, error: const SocketException('offline')),
    );
    expect(find.text('ride 1'), findsOneWidget);
    expect(find.byKey(const Key('state_banner')), findsOneWidget);
  });

  testWidgets('other errors show the mapped message in Arabic', (tester) async {
    await pump(
      tester,
      view(
        error: const PostgrestException(message: 'raw', code: '42501'),
      ),
      locale: const Locale('ar'),
    );
    expect(find.byKey(const Key('state_error')), findsOneWidget);
    expect(find.text('ليس لديك صلاحية للقيام بهذا.'), findsOneWidget);
    expect(find.textContaining('raw'), findsNothing);
  });

  testWidgets('session expired offers "Sign in again", which signs out', (
    tester,
  ) async {
    await pump(
      tester,
      view(
        error: const PostgrestException(message: 'jwt', code: 'PGRST301'),
      ),
    );
    expect(find.byKey(const Key('state_session_expired')), findsOneWidget);

    await tester.tap(find.byKey(const Key('state_action')));
    await tester.pump();
    expect(auth.isSignedIn, isFalse);
    expect(signOuts, [true]);
  });

  testWidgets('pull-to-refresh works on the empty and error states', (
    tester,
  ) async {
    var refreshes = 0;
    await pump(tester, view(onRefresh: () async => refreshes++));

    await tester.fling(
      find.text('Aucun trajet trouvé'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(refreshes, 1);
  });
}
