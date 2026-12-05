// Golden images of every design-system component, left to right
// (French) and right to left (Arabic). The sections are the gallery's own
// (lib/design/gallery/component_gallery.dart), so a component added to the
// gallery gets its goldens here.
//
// Update after an intended visual change:
//   flutter test test/design --update-goldens
// Review screenshots of the whole gallery (build/review/), on demand:
//   flutter test test/design --update-goldens --dart-define=REVIEW_SHOTS=true
//
// Goldens depend on the platform's font rendering; they are made on
// Windows. CI runs on Linux and skips them: flutter test --exclude-tags golden.
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/design/gallery/component_gallery.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/app_state_provider.dart';

import 'font_loader.dart';

const _reviewShots = bool.fromEnvironment('REVIEW_SHOTS');

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await initFormats();
  });

  Widget harness(Locale locale, Widget child, {Widget? review}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    locale: locale,
    supportedLocales: appLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    // Reduced motion: skeletons stand still, so frames are stable.
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: review != null
            ? Align(
                alignment: AlignmentDirectional.topStart,
                child: RepaintBoundary(
                  key: const Key('review'),
                  child: SizedBox(
                    width: 720,
                    child: FittedBox(
                      fit: BoxFit.fitWidth,
                      alignment: AlignmentDirectional.topStart,
                      child: ColoredBox(
                        color: AppColorsLight.background,
                        child: SizedBox(
                          width: 360,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.all(
                              AppSpace.s16,
                            ),
                            child: review,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Align(
                alignment: AlignmentDirectional.topStart,
                child: RepaintBoundary(
                  key: const Key('golden'),
                  child: ColoredBox(
                    color: AppColorsLight.background,
                    child: SizedBox(
                      width: 360,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(AppSpace.s16),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );

  Future<void> setSurface(WidgetTester tester, double height) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = Size(360 * 2, height * 2);
    addTearDown(tester.view.reset);
  }

  const directions = {'ltr': Locale('fr'), 'rtl': Locale('ar', 'TN')};

  for (final section in gallerySections) {
    for (final entry in directions.entries) {
      testWidgets('${section.id} ${entry.key}', (tester) async {
        await setSurface(tester, 1600);
        await tester.pumpWidget(
          harness(entry.value, GallerySectionView(section: section)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          Directionality.of(tester.element(find.byKey(const Key('golden')))),
          entry.key == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
        );
        await expectLater(
          find.byKey(const Key('golden')),
          matchesGoldenFile('goldens/${section.id}_${entry.key}.png'),
        );
      });
    }
  }

  // The whole gallery as one picture per language, for the design review,
  // drawn at 2x (a 360 dp wide phone at 720 px).
  for (final lang in ['fr', 'ar']) {
    testWidgets('review screenshot $lang', (tester) async {
      await setSurface(tester, 9000);
      tester.view.physicalSize = const Size(1440, 18000);
      await tester.pumpWidget(
        harness(
          lang == 'ar' ? const Locale('ar', 'TN') : const Locale('fr'),
          const SizedBox.shrink(),
          review: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in gallerySections) GallerySectionView(section: s),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byKey(const Key('review')),
        matchesGoldenFile('../../build/review/gallery-$lang.png'),
      );
    }, skip: !_reviewShots);
  }
}
