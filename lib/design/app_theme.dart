import 'package:flutter/material.dart';

import 'components/app_transitions.dart';
import 'tokens/colors.dart';
import 'tokens/layout.dart';
import 'tokens/system_bars.dart';
import 'tokens/typography.dart';

/// The app's [ThemeData], built only from the tokens in `tokens/`.
abstract final class AppTheme {
  static ThemeData light() => _build(AppColors.light);

  static ThemeData _build(AppColors c) {
    final text = AppType.textTheme(
      strong: c.onSurface,
      text: c.onSurfaceVariant,
      subtle: c.muted,
    );

    final scheme = ColorScheme(
      brightness: Brightness.light,
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.onPrimaryContainer,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      secondaryContainer: c.secondaryContainer,
      onSecondaryContainer: c.onSecondaryContainer,
      tertiary: c.accent,
      onTertiary: c.primary,
      error: c.danger,
      onError: c.onDanger,
      errorContainer: c.dangerContainer,
      onErrorContainer: c.danger,
      surface: c.surface,
      onSurface: c.onSurface,
      onSurfaceVariant: c.onSurfaceVariant,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.background,
      surfaceContainer: c.background,
      surfaceContainerHigh: c.surface,
      surfaceContainerHighest: c.background,
      outline: c.borderStrong,
      outlineVariant: c.border,
      shadow: AppElevation.shadowColor,
      scrim: Colors.black,
      inverseSurface: c.primary,
      onInverseSurface: c.onPrimary,
      inversePrimary: c.accent,
    );

    OutlineInputBorder inputBorder(Color color, double width) =>
        OutlineInputBorder(
          borderRadius: AppRadius.mdAll,
          borderSide: BorderSide(color: color, width: width),
        );

    const buttonShape = RoundedRectangleBorder(borderRadius: AppRadius.mdAll);
    final buttonText = AppType.label.copyWith(fontSize: AppType.body.fontSize);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppType.fontFamily,
      textTheme: text,
      primaryTextTheme: text,
      extensions: [c],
      scaffoldBackgroundColor: c.background,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      // Shared axis X for every pushed page on Android (with predictive
      // back); iOS keeps its own swipe-back transition.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.fuchsia: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.linux: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.windows: SharedAxisPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.surface,
        foregroundColor: c.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: AppElevation.shadowColor.withValues(alpha: 0.2),
        centerTitle: true,
        systemOverlayStyle: AppSystemBars.onCanvas,
        titleTextStyle: AppType.heading.copyWith(color: c.onSurface),
        iconTheme: IconThemeData(color: c.onSurface, size: 24),
        actionsIconTheme: IconThemeData(color: c.onSurface, size: 24),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.action,
          foregroundColor: c.onAction,
          minimumSize: const Size(AppSpace.minTouch, AppSpace.minTouch),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s24,
            vertical: AppSpace.s12,
          ),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.action,
          foregroundColor: c.onAction,
          elevation: 0,
          minimumSize: const Size(AppSpace.minTouch, AppSpace.minTouch),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s24,
            vertical: AppSpace.s12,
          ),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.primary,
          side: BorderSide(color: c.primary, width: 1.5),
          minimumSize: const Size(AppSpace.minTouch, AppSpace.minTouch),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s24,
            vertical: AppSpace.s12,
          ),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.secondary,
          minimumSize: const Size(AppSpace.minTouch, AppSpace.minTouch),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s12,
            vertical: AppSpace.s8,
          ),
          shape: buttonShape,
          textStyle: buttonText,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(AppSpace.minTouch, AppSpace.minTouch),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s12,
        ),
        hintStyle: AppType.body.copyWith(color: c.muted),
        labelStyle: AppType.body.copyWith(color: c.onSurfaceVariant),
        floatingLabelStyle: AppType.label.copyWith(color: c.primary),
        helperStyle: AppType.caption.copyWith(color: c.muted),
        errorStyle: AppType.caption.copyWith(color: c.danger),
        counterStyle: AppType.caption.copyWith(color: c.muted),
        prefixIconColor: c.muted,
        suffixIconColor: c.muted,
        border: inputBorder(c.borderStrong, 1),
        enabledBorder: inputBorder(c.borderStrong, 1),
        focusedBorder: inputBorder(c.primary, 2),
        errorBorder: inputBorder(c.danger, 1.5),
        focusedErrorBorder: inputBorder(c.danger, 2),
        disabledBorder: inputBorder(c.border, 1),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: BorderSide(color: c.border),
        ),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.primaryContainer,
        disabledColor: c.background,
        checkmarkColor: c.primary,
        side: BorderSide(color: c.border),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
        labelStyle: AppType.label.copyWith(color: c.onSurfaceVariant),
        secondaryLabelStyle: AppType.label.copyWith(color: c.primary),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s8,
          vertical: AppSpace.s4,
        ),
      ),
      dividerTheme: DividerThemeData(color: c.divider, thickness: 1, space: 1),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        elevation: 3,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.primary,
        contentTextStyle: AppType.body.copyWith(color: c.onPrimary),
        actionTextColor: c.accent,
        behavior: SnackBarBehavior.floating,
        elevation: 3,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        titleTextStyle: AppType.heading.copyWith(color: c.onSurface),
        contentTextStyle: AppType.body.copyWith(color: c.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.lg),
          ),
        ),
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        dragHandleSize: const Size(32, 4),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s4,
        ),
        minTileHeight: AppSpace.minTouch + AppSpace.s8,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        titleTextStyle: AppType.body.copyWith(
          color: c.onSurface,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: AppType.caption.copyWith(color: c.muted),
        iconColor: c.muted,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: AppSpace.s72,
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: c.actionContainer,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelPadding: const EdgeInsetsDirectional.only(top: AppSpace.s4),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppIconSize.md,
            color: states.contains(WidgetState.selected)
                ? c.onActionContainer
                : c.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppType.caption.copyWith(
                  color: c.action,
                  fontWeight: FontWeight.w700,
                )
              : AppType.caption.copyWith(
                  color: c.muted,
                  fontWeight: FontWeight.w500,
                ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: c.primary,
        selectedItemColor: c.accent,
        unselectedItemColor: c.onPrimaryMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: AppType.caption.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: AppType.caption,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.onSecondary : c.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.secondary : c.border,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStateProperty.all(c.onPrimary),
        side: BorderSide(color: c.borderStrong, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppSpace.s4)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.action,
        linearTrackColor: c.secondaryContainer,
        circularTrackColor: c.primaryContainer,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.primary,
          borderRadius: AppRadius.smAll,
        ),
        textStyle: AppType.caption.copyWith(color: c.onPrimary),
      ),
    );
  }
}
