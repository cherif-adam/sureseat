import 'package:flutter/widgets.dart';

import 'colors.dart';

/// Spacing on a 4-pt grid. Names are the value in dp.
abstract final class AppSpace {
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;
  static const double s56 = 56;
  static const double s64 = 64;
  static const double s72 = 72;
  static const double s80 = 80;

  /// The side margin of a screen's content.
  static const double screen = s16;

  /// The side margin of content on a hero header.
  static const double hero = s20;

  /// Minimum touch target (Material and WCAG 2.5.8).
  static const double minTouch = 48;
}

/// Icon sizes: one family (Material outlined; filled for a selected tab),
/// two sizes.
abstract final class AppIconSize {
  /// Inside buttons, fields, badges and rows.
  static const double sm = 20;

  /// Navigation, app bars, standalone icons.
  static const double md = 24;
}

/// Corner radii: 8 / 12 / 20 / full.
abstract final class AppRadius {
  /// Chips and small controls.
  static const double sm = 8;

  /// Cards, buttons, inputs, list rows.
  static const double md = 12;

  /// Sheets, dialogs and floating cards.
  static const double lg = 20;

  /// Pills and avatars.
  static const double full = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));
}

/// Soft navy-tinted shadows. Redesigned screens use only [floating], for
/// elements that float over the canvas or a hero (the search card); resting
/// surfaces have a 1 px border instead.
abstract final class AppElevation {
  /// The one shadow of floating cards.
  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x140D2B55), // navy, 8 %
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];

  /// Resting cards and list groups.
  static const List<BoxShadow> level1 = [
    BoxShadow(
      color: Color(0x120D2B55), // navy, 7 %
      blurRadius: 12,
      offset: Offset(0, 2),
    ),
  ];

  /// Raised cards, pressed-up surfaces, app bar when scrolled.
  static const List<BoxShadow> level2 = [
    BoxShadow(
      color: Color(0x170D2B55), // navy, 9 %
      blurRadius: 24,
      offset: Offset(0, 6),
    ),
    BoxShadow(
      color: Color(0x0A0D2B55), // navy, 4 %
      blurRadius: 6,
      offset: Offset(0, 1),
    ),
  ];

  /// Sheets, dialogs, snackbars.
  static const List<BoxShadow> level3 = [
    BoxShadow(
      color: Color(0x240D2B55), // navy, 14 %
      blurRadius: 32,
      offset: Offset(0, 12),
    ),
  ];

  /// The shadow colour Material widgets use with a numeric elevation.
  static const Color shadowColor = AppColorsLight.primary;
}
