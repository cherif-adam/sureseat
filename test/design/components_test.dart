// Behaviour of the design-system tokens and components
// (the goldens in golden_test.dart cover how they look).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/app_state_provider.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Widget app(Widget child, {Locale locale = const Locale('fr')}) => MaterialApp(
  theme: AppTheme.light(),
  locale: locale,
  supportedLocales: appLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('tokens', () {
    test('text colours reach 4.5:1 on their backgrounds (WCAG AA)', () {
      const c = AppColors.light;
      final pairs = <String, (Color, Color)>{
        'onSurface/surface': (c.onSurface, c.surface),
        'onSurfaceVariant/surface': (c.onSurfaceVariant, c.surface),
        'muted/surface': (c.muted, c.surface),
        'muted/background': (c.muted, c.background),
        'onPrimary/primary': (c.onPrimary, c.primary),
        'secondary/surface': (c.secondary, c.surface),
        'onSecondary/secondary': (c.onSecondary, c.secondary),
        'onSecondaryContainer/secondaryContainer': (
          c.onSecondaryContainer,
          c.secondaryContainer,
        ),
        'onPrimaryContainer/primaryContainer': (
          c.onPrimaryContainer,
          c.primaryContainer,
        ),
        'onPrimaryMuted/primary': (c.onPrimaryMuted, c.primary),
        'accent/primary': (c.accent, c.primary),
        'success/surface': (c.success, c.surface),
        'success/successContainer': (c.success, c.successContainer),
        'onSuccess/success': (c.onSuccess, c.success),
        'warning/warningContainer': (c.warning, c.warningContainer),
        'onWarning/warning': (c.onWarning, c.warning),
        'danger/surface': (c.danger, c.surface),
        'danger/dangerContainer': (c.danger, c.dangerContainer),
        'onDanger/danger': (c.onDanger, c.danger),
        'muted/border (disabled button)': (c.muted, c.border),
        // The teal action, and text on both stops of the hero.
        'onAction/action': (c.onAction, c.action),
        'action/surface': (c.action, c.surface),
        'onActionContainer/actionContainer': (
          c.onActionContainer,
          c.actionContainer,
        ),
        'onSurfaceVariant/divider (segment)': (c.onSurfaceVariant, c.divider),
        'onHero/heroStart': (c.onHero, c.heroStart),
        'onHero/heroEnd': (c.onHero, c.heroEnd),
        'onHeroMuted/heroStart': (c.onHeroMuted, c.heroStart),
        'onHeroMuted/heroEnd': (c.onHeroMuted, c.heroEnd),
        'heroAccent/heroStart': (c.heroAccent, c.heroStart),
        'heroAccent/heroEnd': (c.heroAccent, c.heroEnd),
        'onHero/heroControl over heroEnd (language pill)': (
          c.onHero,
          Color.alphaBlend(c.heroControl, c.heroEnd),
        ),
        'onDanger/danger (badge)': (c.onDanger, c.danger),
      };
      for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: name);
      }
      // Input borders: non-text contrast 3:1.
      expect(contrast(c.borderStrong, c.surface), greaterThanOrEqualTo(3));
    });

    test('the theme uses the bundled font, nothing fetched at runtime', () {
      final theme = AppTheme.light();
      expect(theme.textTheme.bodyMedium!.fontFamily, AppType.fontFamily);
      expect(theme.textTheme.displayLarge!.fontFamily, AppType.fontFamily);
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, isNot(contains('google_fonts')));
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        expect(pubspec, contains('assets/fonts/IBMPlexSansArabic-$w.ttf'));
        expect(
          File('assets/fonts/IBMPlexSansArabic-$w.ttf').existsSync(),
          isTrue,
        );
      }
    });

    test('the type scale has six steps and no letter spacing', () {
      const steps = [
        AppType.display,
        AppType.title,
        AppType.heading,
        AppType.body,
        AppType.label,
        AppType.caption,
      ];
      final sizes = steps.map((s) => s.fontSize!).toList();
      expect(sizes, orderedEquals([...sizes]..sort((a, b) => b.compareTo(a))));
      expect(sizes.toSet(), hasLength(6));
      for (final s in steps) {
        expect(s.letterSpacing, isNull);
      }
    });

    testWidgets('motion is zero when the system asks for less', (tester) async {
      late Duration normal, reduced;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            normal = AppMotion.of(context, AppMotion.medium);
            return MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (context) {
                  reduced = AppMotion.of(context, AppMotion.medium);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      );
      expect(normal, const Duration(milliseconds: 250));
      expect(reduced, Duration.zero);
    });
  });

  group('AppButton', () {
    testWidgets('every variant is at least 48 dp tall', (tester) async {
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton.primary(label: 'a', onPressed: () {}),
              AppButton.secondary(label: 'b', onPressed: () {}),
              AppButton.text(label: 'c', onPressed: () {}),
              AppButton.danger(label: 'd', onPressed: () {}),
            ],
          ),
        ),
      );
      for (final b in tester.widgetList<AppButton>(find.byType(AppButton))) {
        final size = tester.getSize(find.byWidget(b));
        expect(size.height, greaterThanOrEqualTo(48), reason: b.label);
        expect(size.width, greaterThanOrEqualTo(48), reason: b.label);
      }
    });

    testWidgets('loading: spinner, ignores taps, keeps its label for '
        'screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        app(
          AppButton.primary(
            label: 'Publier',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppButton), warnIfMissed: false);
      expect(taps, 0);
      expect(
        tester.getSemantics(find.byType(AppButton)),
        matchesSemantics(
          label: 'Publier',
          value: 'Chargement…',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      handle.dispose();
    });

    testWidgets('enabled: a button with its label; null onPressed disables', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton.primary(
                key: const Key('on'),
                label: 'Chercher',
                onPressed: () => taps++,
              ),
              const AppButton.primary(
                key: Key('off'),
                label: 'Réserver',
                onPressed: null,
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('on')));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.byKey(const Key('on'))),
        matchesSemantics(
          label: 'Chercher',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.byKey(const Key('off'))),
        matchesSemantics(
          label: 'Réserver',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      handle.dispose();
    });
  });

  group('AppTextField', () {
    testWidgets('label, helper, error and counter', (tester) async {
      await tester.pumpWidget(
        app(
          const SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(label: 'Nom', hint: 'Votre nom', helper: 'Aide'),
                AppTextField(hint: 'Email', errorText: 'Email invalide'),
                AppTextField(hint: 'Description', maxLength: 80),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Nom'), findsOneWidget);
      expect(find.text('Aide'), findsOneWidget);
      expect(find.text('Email invalide'), findsOneWidget);
      expect(find.text('0/80'), findsOneWidget);
    });

    testWidgets('password: hidden, toggled by a labelled button', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const SizedBox(
            width: 320,
            child: AppTextField.password(label: 'Mot de passe'),
          ),
        ),
      );
      EditableText field() => tester.widget(find.byType(EditableText));
      expect(field().obscureText, isTrue);
      expect(find.byTooltip('Afficher le mot de passe'), findsOneWidget);
      await tester.tap(find.byTooltip('Afficher le mot de passe'));
      await tester.pump();
      expect(field().obscureText, isFalse);
      expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
    });
  });

  group('badges and avatars', () {
    testWidgets('a status badge always has an icon next to its word', (
      tester,
    ) async {
      for (final tone in StatusTone.values) {
        await tester.pumpWidget(app(StatusBadge(label: tone.name, tone: tone)));
        expect(find.text(tone.name), findsOneWidget);
        expect(find.byType(Icon), findsOneWidget, reason: tone.name);
      }
    });

    test('initials', () {
      expect(AppAvatar.initials('Sami Ben Ali'), 'SA');
      expect(AppAvatar.initials('  leïla '), 'L');
      expect(AppAvatar.initials(''), '?');
      // Demo names (query 21): the bracket is not an initial.
      expect(AppAvatar.initials('Nour (demo)'), 'N');
      expect(AppAvatar.initials('Sami B. (demo)'), 'SB');
      expect(AppAvatar.initials('(demo)'), '?');
      // Arabic: no case, and kept apart so they don't join.
      expect(AppAvatar.initials('سامي بن علي'), 'س‌ع');
    });
  });

  testWidgets('list row chevron points the reading direction', (tester) async {
    Future<IconData?> chevron(Locale locale) async {
      await tester.pumpWidget(
        app(
          AppListRow(title: 'x', onTap: () {}),
          locale: locale,
        ),
      );
      return tester
          .widgetList<Icon>(find.byType(Icon))
          .map((i) => i.icon)
          .firstWhere(
            (i) =>
                i == Icons.chevron_right_rounded ||
                i == Icons.chevron_left_rounded,
            orElse: () => null,
          );
    }

    expect(await chevron(const Locale('fr')), Icons.chevron_right_rounded);
    expect(await chevron(const Locale('ar', 'TN')), Icons.chevron_left_rounded);
  });
}
