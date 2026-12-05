// Behaviour of the new components (goldens cover how they look).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/app_state_provider.dart';

import 'font_loader.dart';

Widget app(
  Widget child, {
  Locale locale = const Locale('fr'),
  bool reduceMotion = false,
}) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  supportedLocales: appLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
    child: child!,
  ),
  home: Scaffold(body: Center(child: child)),
);

RideCard rideCard({VoidCallback? onTap, Widget? actions}) => RideCard(
  departureTime: '07:30',
  from: 'Tunis',
  to: 'Sousse',
  price: '12 DT',
  priceCaption: 'par place',
  driverName: 'Sami Ben Ali',
  seatsLabel: '3 places',
  semanticLabel: '07:30, de Tunis à Sousse, 12 DT par place, Sami, 3 places',
  actions: actions,
  onTap: onTap,
);

void main() {
  // Real glyph widths: the ride card measures its text to choose a layout.
  setUpAll(loadAppFonts);

  group('SegmentedControl', () {
    Widget control(
      bool selected,
      ValueChanged<bool> onChanged, {
      Locale locale = const Locale('fr'),
    }) => app(
      SizedBox(
        width: 320,
        child: SegmentedControl<bool>(
          segments: const [
            Segment(value: false, label: 'Passager', key: Key('p')),
            Segment(value: true, label: 'Conducteur', key: Key('d')),
          ],
          selected: selected,
          onChanged: onChanged,
        ),
      ),
      locale: locale,
    );

    testWidgets('48 dp tall; a tap on the other segment selects it', (
      tester,
    ) async {
      bool? picked;
      await tester.pumpWidget(control(false, (v) => picked = v));
      expect(
        tester.getSize(find.byType(SegmentedControl<bool>)).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.byKey(const Key('p')));
      expect(picked, isNull, reason: 'already selected');
      await tester.tap(find.byKey(const Key('d')));
      expect(picked, isTrue);
    });

    testWidgets('screen readers hear the selected segment', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(control(true, (_) {}));
      expect(
        tester.getSemantics(find.byKey(const Key('d'))),
        matchesSemantics(
          label: 'Conducteur',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('the first segment is on the right in Arabic', (tester) async {
      await tester.pumpWidget(
        control(false, (_) {}, locale: const Locale('ar', 'TN')),
      );
      expect(
        tester.getCenter(find.byKey(const Key('p'))).dx,
        greaterThan(tester.getCenter(find.byKey(const Key('d'))).dx),
      );
    });
  });

  group('AppNavigationBar', () {
    Widget bar({int? badge}) => app(
      AppNavigationBar(
        selectedIndex: 0,
        onSelected: (_) {},
        destinations: [
          const AppNavDestination(
            icon: Icons.search_outlined,
            selectedIcon: Icons.search,
            label: 'Rechercher',
          ),
          const AppNavDestination(
            icon: Icons.add,
            selectedIcon: Icons.add,
            label: 'Publier',
            emphasized: true,
          ),
          AppNavDestination(
            icon: Icons.chat_bubble_outline,
            selectedIcon: Icons.chat_bubble,
            label: 'Messages',
            badgeCount: badge,
          ),
        ],
      ),
    );

    testWidgets('labels always shown; the badge only with a count', (
      tester,
    ) async {
      await tester.pumpWidget(bar());
      expect(find.text('Rechercher'), findsOneWidget);
      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      await tester.pumpWidget(bar(badge: 3));
      expect(find.text('3'), findsOneWidget);
    });
  });

  group('RideCard', () {
    testWidgets('shows the first name, never a rating', (tester) async {
      await tester.pumpWidget(app(SizedBox(width: 360, child: rideCard())));
      expect(find.text('Sami'), findsOneWidget);
      expect(find.text('Sami Ben Ali'), findsNothing);
      expect(find.byIcon(Icons.star), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
    });

    testWidgets('one tappable surface; its actions are separate buttons', (
      tester,
    ) async {
      var cardTaps = 0, bookTaps = 0;
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          SizedBox(
            width: 360,
            child: rideCard(
              onTap: () => cardTaps++,
              actions: AppButton.primary(
                key: const Key('book'),
                label: 'Réserver',
                expand: false,
                onPressed: () => bookTaps++,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Tunis'));
      expect(cardTaps, 1);
      await tester.tap(find.byKey(const Key('book')));
      expect((cardTaps, bookTaps), (1, 1));
      expect(
        find.bySemanticsLabel(RegExp('^07:30, de Tunis à Sousse')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Réserver'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('with large text the price goes under the route', (
      tester,
    ) async {
      Future<double> priceTop(double scale) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: app(SizedBox(width: 288, child: rideCard())),
          ),
        );
        return tester.getTopLeft(find.text('12 DT')).dy -
            tester.getTopLeft(find.text('07:30').first).dy;
      }

      expect(await priceTop(1), lessThan(8)); // beside the time
      expect(await priceTop(2), greaterThan(40)); // under the route
      expect(tester.takeException(), isNull);
    });
  });

  group('motion', () {
    testWidgets('a staggered item is there at once under reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const StaggeredEntrance(index: 5, child: Text('x')),
          reduceMotion: true,
        ),
      );
      final opacity = tester.widgetList<Opacity>(
        find.ancestor(of: find.text('x'), matching: find.byType(Opacity)),
      );
      expect(opacity, isEmpty);
    });

    testWidgets('FadeThroughStack keeps each child state when switching', (
      tester,
    ) async {
      Widget stack(int index) => app(
        SizedBox(
          width: 200,
          height: 200,
          child: FadeThroughStack(
            index: index,
            children: const [
              _Counter(key: Key('a')),
              _Counter(key: Key('b')),
            ],
          ),
        ),
      );
      await tester.pumpWidget(stack(0));
      await tester.tap(find.byKey(const Key('a')));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
      await tester.pumpWidget(stack(1));
      await tester.pumpAndSettle();
      await tester.pumpWidget(stack(0));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget, reason: 'count kept');
    });
  });

  group('OverlapColumn', () {
    testWidgets('the overlay straddles the base and receives taps', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          SizedBox(
            width: 300,
            child: OverlapColumn(
              overlap: 40,
              base: const SizedBox(height: 100),
              overlay: GestureDetector(
                key: const Key('overlay'),
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(height: 80),
              ),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(OverlapColumn)).height, 140);
      // A point inside the overlapping band.
      final top = tester.getTopLeft(find.byKey(const Key('overlay')));
      await tester.tapAt(top + const Offset(20, 10));
      expect(taps, 1);
    });
  });

  group('RouteMotif', () {
    testWidgets('mirrors in right to left', (tester) async {
      Future<bool> mirrored(Locale locale) async {
        await tester.pumpWidget(
          app(
            const SizedBox(width: 200, height: 120, child: RouteMotif.hero()),
            locale: locale,
          ),
        );
        final paint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(RouteMotif),
            matching: find.byType(CustomPaint),
          ),
        );
        return (paint.painter! as RouteMotifPainter).mirrored;
      }

      expect(await mirrored(const Locale('fr')), isFalse);
      expect(await mirrored(const Locale('ar', 'TN')), isTrue);
    });
  });
}

class _Counter extends StatefulWidget {
  const _Counter({super.key});

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _n = 0;

  @override
  Widget build(BuildContext context) =>
      GestureDetector(onTap: () => setState(() => _n++), child: Text('$_n'));
}
