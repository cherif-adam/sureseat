import 'package:flutter/material.dart';

import '../design/design.dart';

/// Login and Register: a navy hero (with the route motif) and a white
/// sheet with the form, rising over the hero's bottom edge with 20 dp
/// corners. The whole page scrolls when the keyboard is up or the text is
/// large; the sheet's white runs to the bottom of the screen.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.hero,
    required this.sheet,
    this.heroFraction = 0.38,
    this.motif = MotifPlacement.around,
  });

  /// The hero's content (logo and promise, or a title with a back button).
  final Widget hero;

  /// The form.
  final Widget sheet;

  /// The hero's minimum share of the screen's height (it grows with large
  /// text).
  final double heroFraction;
  final MotifPlacement motif;

  /// How far the sheet rises over the hero.
  static const double _overlap = AppRadius.lg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.surface,
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: OverlapColumn(
            overlap: _overlap,
            base: HeroHeader(
              motif: motif,
              minHeight: constraints.maxHeight * heroFraction + _overlap,
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpace.hero,
                AppSpace.s8,
                AppSpace.hero,
                AppSpace.s24 + _overlap,
              ),
              child: hero,
            ),
            overlay: Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.lg),
                ),
              ),
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpace.s24,
                AppSpace.s24,
                AppSpace.s24,
                AppSpace.s24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: sheet,
            ),
          ),
        ),
      ),
    );
  }
}

/// "No account yet? Create an account": a muted prompt and a text button,
/// on one line when they fit.
class AuthSwitchRow extends StatelessWidget {
  const AuthSwitchRow({
    super.key,
    required this.prompt,
    required this.action,
    required this.onPressed,
    this.actionKey,
  });

  final String prompt;
  final String action;
  final VoidCallback onPressed;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prompt, style: AppType.body.copyWith(color: c.onSurfaceVariant)),
        AppButton.text(key: actionKey, label: action, onPressed: onPressed),
      ],
    );
  }
}
