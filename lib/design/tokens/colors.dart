import 'package:flutter/material.dart';

/// Colour tokens.
///
/// Three layers:
/// - [BrandPalette]: the raw brand values (navy `#0D2B55`, teal `#2EC4A4`).
///   Only this file and the theme read them.
/// - [AppColorsLight]: the semantic tokens of the light theme as constants,
///   for the few screens not redesigned yet (they stay `const`).
/// - [AppColors]: the same semantic tokens as a [ThemeExtension], read with
///   `context.colors`. Components and redesigned screens use only this, so a
///   dark theme later is one more [AppColors] instance.
///
/// Contrast (WCAG 2.1, checked by test/design/components_test.dart): every
/// text token is at least 4.5:1 on [AppColorsLight.surface] and on its own
/// container colour, and the hero's text tokens on both gradient stops;
/// [AppColorsLight.borderStrong] is 3.7:1 (input borders, non-text 3:1).
/// The bright teal [BrandPalette.teal] is 2.2:1 on white, so it is only for
/// decoration and for icons or text on navy, never text on white.
abstract final class BrandPalette {
  static const Color navy = Color(0xFF0D2B55);
  static const Color navyLight = Color(0xFF1A3F7A);
  static const Color navyHero = Color(0xFF16407A);
  static const Color navyTint = Color(0xFFE8EFF9);
  static const Color teal = Color(0xFF2EC4A4);
  static const Color tealDark = Color(0xFF0B7A66); // 5.3:1 on white
  static const Color tealTint = Color(0xFFE4F8F4);
  static const Color sand = Color(0xFFF3E9DC);
  static const Color white = Color(0xFFFFFFFF);
}

/// The light theme's semantic colours, as compile-time constants.
abstract final class AppColorsLight {
  // Surfaces
  /// Cards, sheets, dialogs, inputs.
  static const Color surface = BrandPalette.white;

  /// The page behind cards (scaffold): the calm canvas.
  static const Color background = Color(0xFFF6F8FB);

  /// Headings and primary text (14:1 on surface).
  static const Color onSurface = BrandPalette.navy;

  /// Body and secondary text (7.5:1).
  static const Color onSurfaceVariant = Color(0xFF4A5568);

  /// Hints, captions, placeholders, disabled-looking text (5.8:1).
  static const Color muted = Color(0xFF5B6676);

  /// Decorative borders and dividers (not for meaning).
  static const Color border = Color(0xFFE2E8F0);
  static const Color divider = Color(0xFFEDF0F7);

  /// Input and control borders (3.7:1, non-text contrast).
  static const Color borderStrong = Color(0xFF7A8496);

  // Brand roles
  static const Color primary = BrandPalette.navy;
  static const Color onPrimary = BrandPalette.white;
  static const Color primaryContainer = BrandPalette.navyTint;
  static const Color onPrimaryContainer = BrandPalette.navy;

  /// Muted text and icons on a primary (navy) background (7.3:1).
  static const Color onPrimaryMuted = Color(0xFFA9BDD6);

  /// Teal for text and buttons on light surfaces (5.3:1).
  static const Color secondary = BrandPalette.tealDark;
  static const Color onSecondary = BrandPalette.white;
  static const Color secondaryContainer = BrandPalette.tealTint;
  static const Color onSecondaryContainer = BrandPalette.tealDark;

  /// Bright brand teal: decoration, and icons or text on navy only.
  static const Color accent = BrandPalette.teal;

  // The one primary action of a screen, and active states (selected tab,
  // selected segment): teal, about 10 % of a screen.
  static const Color action = BrandPalette.tealDark;
  static const Color onAction = BrandPalette.white;
  static const Color actionContainer = BrandPalette.tealTint;
  static const Color onActionContainer = BrandPalette.tealDark;

  // Hero areas: the navy gradient and what sits on it.
  static const Color heroStart = BrandPalette.navy;
  static const Color heroEnd = BrandPalette.navyHero;

  /// Text on the hero (10.3:1 on the lighter stop).
  static const Color onHero = BrandPalette.white;

  /// Secondary text on the hero (5.3:1 on the lighter stop).
  static const Color onHeroMuted = Color(0xFFA9BDD6);

  /// Teal on the hero (4.7:1 on the lighter stop).
  static const Color heroAccent = BrandPalette.teal;

  /// The route motif on the hero: white at 7 %.
  static const Color heroMotif = Color(0x12FFFFFF);

  /// Controls on the hero (the language pill): white at 14 %.
  static const Color heroControl = Color(0x24FFFFFF);

  /// The warm counterpoint of the illustration motif.
  static const Color sand = BrandPalette.sand;

  // Status
  static const Color success = Color(0xFF1E7B4C);
  static const Color onSuccess = BrandPalette.white;
  static const Color successContainer = Color(0xFFE6F4EC);

  static const Color warning = Color(0xFF8A5000);
  static const Color onWarning = BrandPalette.white;
  static const Color warningContainer = Color(0xFFFFF4E0);

  static const Color danger = Color(0xFFC62828);
  static const Color onDanger = BrandPalette.white;
  static const Color dangerContainer = Color(0xFFFDECEC);

  /// Skeleton placeholders and the shimmer that crosses them.
  static const Color skeleton = Color(0xFFE6EAF1);
  static const Color skeletonHighlight = Color(0xFFF3F5F9);

  /// The hero gradient (text on it uses [onHero]).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [heroStart, heroEnd],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );
}

/// Semantic colours as a theme extension: `context.colors.primary`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.surface,
    required this.background,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.muted,
    required this.border,
    required this.divider,
    required this.borderStrong,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.onPrimaryMuted,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.accent,
    required this.action,
    required this.onAction,
    required this.actionContainer,
    required this.onActionContainer,
    required this.heroStart,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.heroAccent,
    required this.heroMotif,
    required this.heroControl,
    required this.sand,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.danger,
    required this.onDanger,
    required this.dangerContainer,
    required this.skeleton,
    required this.skeletonHighlight,
  });

  static const AppColors light = AppColors(
    surface: AppColorsLight.surface,
    background: AppColorsLight.background,
    onSurface: AppColorsLight.onSurface,
    onSurfaceVariant: AppColorsLight.onSurfaceVariant,
    muted: AppColorsLight.muted,
    border: AppColorsLight.border,
    divider: AppColorsLight.divider,
    borderStrong: AppColorsLight.borderStrong,
    primary: AppColorsLight.primary,
    onPrimary: AppColorsLight.onPrimary,
    primaryContainer: AppColorsLight.primaryContainer,
    onPrimaryContainer: AppColorsLight.onPrimaryContainer,
    onPrimaryMuted: AppColorsLight.onPrimaryMuted,
    secondary: AppColorsLight.secondary,
    onSecondary: AppColorsLight.onSecondary,
    secondaryContainer: AppColorsLight.secondaryContainer,
    onSecondaryContainer: AppColorsLight.onSecondaryContainer,
    accent: AppColorsLight.accent,
    action: AppColorsLight.action,
    onAction: AppColorsLight.onAction,
    actionContainer: AppColorsLight.actionContainer,
    onActionContainer: AppColorsLight.onActionContainer,
    heroStart: AppColorsLight.heroStart,
    heroEnd: AppColorsLight.heroEnd,
    onHero: AppColorsLight.onHero,
    onHeroMuted: AppColorsLight.onHeroMuted,
    heroAccent: AppColorsLight.heroAccent,
    heroMotif: AppColorsLight.heroMotif,
    heroControl: AppColorsLight.heroControl,
    sand: AppColorsLight.sand,
    success: AppColorsLight.success,
    onSuccess: AppColorsLight.onSuccess,
    successContainer: AppColorsLight.successContainer,
    warning: AppColorsLight.warning,
    onWarning: AppColorsLight.onWarning,
    warningContainer: AppColorsLight.warningContainer,
    danger: AppColorsLight.danger,
    onDanger: AppColorsLight.onDanger,
    dangerContainer: AppColorsLight.dangerContainer,
    skeleton: AppColorsLight.skeleton,
    skeletonHighlight: AppColorsLight.skeletonHighlight,
  );

  final Color surface;
  final Color background;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color muted;
  final Color border;
  final Color divider;
  final Color borderStrong;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color onPrimaryMuted;
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color accent;
  final Color action;
  final Color onAction;
  final Color actionContainer;
  final Color onActionContainer;
  final Color heroStart;
  final Color heroEnd;
  final Color onHero;
  final Color onHeroMuted;
  final Color heroAccent;
  final Color heroMotif;
  final Color heroControl;
  final Color sand;
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color danger;
  final Color onDanger;
  final Color dangerContainer;
  final Color skeleton;
  final Color skeletonHighlight;

  /// The hero header's gradient, top-start to bottom-end (mirrors in RTL).
  LinearGradient get heroGradient => LinearGradient(
    colors: [heroStart, heroEnd],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );

  @override
  AppColors copyWith({Color? primary, Color? surface}) => AppColors(
    surface: surface ?? this.surface,
    background: background,
    onSurface: onSurface,
    onSurfaceVariant: onSurfaceVariant,
    muted: muted,
    border: border,
    divider: divider,
    borderStrong: borderStrong,
    primary: primary ?? this.primary,
    onPrimary: onPrimary,
    primaryContainer: primaryContainer,
    onPrimaryContainer: onPrimaryContainer,
    onPrimaryMuted: onPrimaryMuted,
    secondary: secondary,
    onSecondary: onSecondary,
    secondaryContainer: secondaryContainer,
    onSecondaryContainer: onSecondaryContainer,
    accent: accent,
    action: action,
    onAction: onAction,
    actionContainer: actionContainer,
    onActionContainer: onActionContainer,
    heroStart: heroStart,
    heroEnd: heroEnd,
    onHero: onHero,
    onHeroMuted: onHeroMuted,
    heroAccent: heroAccent,
    heroMotif: heroMotif,
    heroControl: heroControl,
    sand: sand,
    success: success,
    onSuccess: onSuccess,
    successContainer: successContainer,
    warning: warning,
    onWarning: onWarning,
    warningContainer: warningContainer,
    danger: danger,
    onDanger: onDanger,
    dangerContainer: dangerContainer,
    skeleton: skeleton,
    skeletonHighlight: skeletonHighlight,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      surface: l(surface, other.surface),
      background: l(background, other.background),
      onSurface: l(onSurface, other.onSurface),
      onSurfaceVariant: l(onSurfaceVariant, other.onSurfaceVariant),
      muted: l(muted, other.muted),
      border: l(border, other.border),
      divider: l(divider, other.divider),
      borderStrong: l(borderStrong, other.borderStrong),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      primaryContainer: l(primaryContainer, other.primaryContainer),
      onPrimaryContainer: l(onPrimaryContainer, other.onPrimaryContainer),
      onPrimaryMuted: l(onPrimaryMuted, other.onPrimaryMuted),
      secondary: l(secondary, other.secondary),
      onSecondary: l(onSecondary, other.onSecondary),
      secondaryContainer: l(secondaryContainer, other.secondaryContainer),
      onSecondaryContainer: l(onSecondaryContainer, other.onSecondaryContainer),
      accent: l(accent, other.accent),
      action: l(action, other.action),
      onAction: l(onAction, other.onAction),
      actionContainer: l(actionContainer, other.actionContainer),
      onActionContainer: l(onActionContainer, other.onActionContainer),
      heroStart: l(heroStart, other.heroStart),
      heroEnd: l(heroEnd, other.heroEnd),
      onHero: l(onHero, other.onHero),
      onHeroMuted: l(onHeroMuted, other.onHeroMuted),
      heroAccent: l(heroAccent, other.heroAccent),
      heroMotif: l(heroMotif, other.heroMotif),
      heroControl: l(heroControl, other.heroControl),
      sand: l(sand, other.sand),
      success: l(success, other.success),
      onSuccess: l(onSuccess, other.onSuccess),
      successContainer: l(successContainer, other.successContainer),
      warning: l(warning, other.warning),
      onWarning: l(onWarning, other.onWarning),
      warningContainer: l(warningContainer, other.warningContainer),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
      dangerContainer: l(dangerContainer, other.dangerContainer),
      skeleton: l(skeleton, other.skeleton),
      skeletonHighlight: l(skeletonHighlight, other.skeletonHighlight),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// The current theme's semantic colours (light until a dark theme exists).
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}
