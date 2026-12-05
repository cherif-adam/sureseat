// Scrolling benchmark for the Search results (goal: no dropped frames
// when scrolling the results list on the phone). Skipped by default;
// run in profile mode on the phone:
//   flutter drive --profile --driver=test_driver/integration_test.dart \
//     --target=perf/search_scroll_test.dart -d <device-id> \
//     --dart-define=SCROLL_PERF=true
// The frame summary goes to build/integration_response_data.json. The app
// runs on the fake backend (1 000 rides, fetched 20 at a time as the
// list scrolls; no network), so only drawing and paging count.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/main.dart';
import 'package:sure_seat/providers/app_state_provider.dart';
import 'package:sure_seat/providers/auth_controller.dart';

import '../test/support/fake_backend.dart';

const _run = bool.fromEnvironment('SCROLL_PERF');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scrolling the Search results', (tester) async {
    FakeData.extraRides = 1000;
    await initFakeSupabase();
    await initFormats();
    final auth = AuthController(
      authStateChanges: const Stream<AuthState>.empty(),
      initialSession: fakeSession(),
      signOutCall: () async {},
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStateProvider(locale: const Locale('fr')),
        child: SureSeatApp(authController: auth),
      ),
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 20),
    );
    final list = find.byType(Scrollable).first;
    expect(
      find.byKey(const ValueKey('ride_card_x0'), skipOffstage: false),
      findsOneWidget,
    );

    await binding.watchPerformance(() async {
      // Down through about 200 rides (10 pages), then back up.
      for (var i = 0; i < 40; i++) {
        await tester.fling(list, const Offset(0, -500), 2500);
        await tester.pumpAndSettle();
      }
      for (var i = 0; i < 12; i++) {
        await tester.fling(list, const Offset(0, 500), 2500);
        await tester.pumpAndSettle();
      }
    }, reportKey: 'search_scroll');
  }, skip: !_run);
}
