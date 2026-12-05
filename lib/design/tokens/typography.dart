import 'package:flutter/material.dart';

/// Typography tokens, on the bundled IBM Plex Sans Arabic.
///
/// One bundled family for Latin and Arabic: IBM Plex Sans Arabic (SIL OFL,
/// `assets/fonts/`, weights 400/500/600/700). Nothing is fetched at runtime.
///
/// A 6-step scale, defined once. Screens pick a step and may change the
/// weight or colour with `copyWith`, never the size. No letter spacing:
/// spacing letters apart breaks the joins of Arabic script.
abstract final class AppType {
  static const String fontFamily =
      'IBMPlexSansArabic'; // l10n-ignore: font family

  /// Tabular figures, for times, prices and counts: digits of equal width,
  /// so columns of numbers line up and don't jump when they change.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// Hero numbers and splash titles. 30 / 38.
  static const TextStyle display = TextStyle(
    fontFamily: fontFamily,
    fontSize: 30,
    height: 1.27,
    fontWeight: FontWeight.w700,
  );

  /// Screen titles and section heroes. 22 / 28.
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    height: 1.3,
    fontWeight: FontWeight.w700,
  );

  /// Card titles, app bar titles, group headings. 17 / 24.
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    height: 1.4,
    fontWeight: FontWeight.w600,
  );

  /// Running text, inputs, list rows. 15 / 22.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.47,
    fontWeight: FontWeight.w400,
  );

  /// Buttons, chips, field labels, badges. 13 / 18.
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    height: 1.38,
    fontWeight: FontWeight.w600,
  );

  /// Helper text, timestamps, metadata. 12 / 16.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.34,
    fontWeight: FontWeight.w400,
  );

  /// Material's 15 text-theme slots, all mapped onto the 6 steps, so
  /// Material widgets that read the theme stay on the scale.
  static TextTheme textTheme({
    required Color strong,
    required Color text,
    required Color subtle,
  }) => TextTheme(
    displayLarge: display.copyWith(color: strong),
    displayMedium: display.copyWith(color: strong),
    displaySmall: title.copyWith(color: strong),
    headlineLarge: title.copyWith(color: strong),
    headlineMedium: title.copyWith(color: strong),
    headlineSmall: heading.copyWith(color: strong),
    titleLarge: heading.copyWith(color: strong),
    titleMedium: body.copyWith(color: strong, fontWeight: FontWeight.w600),
    titleSmall: label.copyWith(color: strong),
    bodyLarge: body.copyWith(color: text),
    bodyMedium: body.copyWith(color: text),
    bodySmall: caption.copyWith(color: subtle),
    labelLarge: label.copyWith(fontSize: body.fontSize),
    labelMedium: label,
    labelSmall: caption.copyWith(fontWeight: FontWeight.w600),
  );
}
