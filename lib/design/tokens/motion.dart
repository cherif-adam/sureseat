import 'package:flutter/widgets.dart';

/// Motion tokens: 150 / 250 / 350 ms.
///
/// Always go through [AppMotion.of]: it returns [Duration.zero] when the
/// system asks for less motion (Android "Remove animations", which Flutter
/// reports as `MediaQuery.disableAnimations`).
abstract final class AppMotion {
  /// Small state changes: press, toggle, fade of a label.
  static const Duration fast = Duration(milliseconds: 150);

  /// Expanding, switching content, snackbars.
  static const Duration medium = Duration(milliseconds: 250);

  /// Page transitions, sheets.
  static const Duration slow = Duration(milliseconds: 350);

  /// Delay between two list items entering (staggered entrance).
  static const Duration stagger = Duration(milliseconds: 35);

  /// One pass of the skeleton shimmer.
  static const Duration shimmer = Duration(milliseconds: 1400);

  /// How far a page moves in a shared-axis transition, and a list item in
  /// its entrance (dp).
  static const double shift = 30;

  /// Entering elements.
  static const Curve enter = Curves.easeOutCubic;

  /// Leaving elements.
  static const Curve exit = Curves.easeInCubic;

  /// Moving between two resting states.
  static const Curve standard = Curves.easeInOutCubic;

  /// Whether the system asked for reduced motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [duration], or zero when the system asked for reduced motion.
  static Duration of(BuildContext context, Duration duration) =>
      reduced(context) ? Duration.zero : duration;
}
