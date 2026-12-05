// Regression (found on a phone): a confirm dialog lays out its AppButton
// actions. AlertDialog sizes itself with IntrinsicWidth, so every widget in
// it must answer intrinsic sizes (a LayoutBuilder can't).
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/app_state_provider.dart';

import 'font_loader.dart';

void main() {
  setUpAll(loadAppFonts);

  for (final destructive in [true, false]) {
    testWidgets('confirm dialog (destructive: $destructive) lays out', (
      tester,
    ) async {
      bool? answer;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('fr'),
          supportedLocales: appLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () async => answer = await showAppConfirmDialog(
                    context: context,
                    title: 'Se déconnecter',
                    message: 'Êtes-vous sûr de vouloir vous déconnecter ?',
                    confirmLabel: 'Déconnecter',
                    cancelLabel: 'Annuler',
                    destructive: destructive,
                    icon: Icons.logout,
                    confirmKey: const Key('confirm'),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('confirm')), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm')));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });
  }
}
