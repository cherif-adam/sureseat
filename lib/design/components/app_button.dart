import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/motion.dart';
import '../tokens/typography.dart';

enum AppButtonVariant {
  /// The one main action of a screen: teal fill (the action colour).
  primary,

  /// An alternative action: navy outline.
  secondary,

  /// A low-emphasis action: teal text, no frame.
  text,

  /// A destructive action (delete, sign out): red fill.
  danger,
}

/// SureSeat's button: four variants, at least 48 dp tall,
/// a loading state that keeps the button's size, and Material's own button
/// semantics (role, enabled state, label).
///
/// Built on Material buttons with an ink ripple; no scale transform (B11).
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.variant,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  }) : variant = AppButtonVariant.text;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
  }) : variant = AppButtonVariant.danger;

  final AppButtonVariant variant;
  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Shows a spinner in place of the content and ignores presses.
  final bool loading;

  /// Takes the full available width (the default, except [AppButton.text]).
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color fill, Color fg, BorderSide? side) = switch (variant) {
      AppButtonVariant.primary => (c.action, c.onAction, null),
      AppButtonVariant.secondary => (
        Colors.transparent,
        c.primary,
        BorderSide(color: c.primary, width: 1.5),
      ),
      AppButtonVariant.text => (Colors.transparent, c.secondary, null),
      AppButtonVariant.danger => (c.danger, c.onDanger, null),
    };
    final filled =
        variant == AppButtonVariant.primary ||
        variant == AppButtonVariant.danger;

    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
        Size(AppSpace.minTouch, AppSpace.minTouch),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsetsDirectional.symmetric(
          horizontal: variant == AppButtonVariant.text
              ? AppSpace.s12
              : AppSpace.s24,
          vertical: AppSpace.s12,
        ),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: side ?? BorderSide.none,
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        AppType.label.copyWith(fontSize: AppType.body.fontSize),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (!filled) return fill;
        if (states.contains(WidgetState.disabled) && !loading) {
          return c.border;
        }
        return fill;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled) && !loading) {
          return c.muted;
        }
        return fg;
      }),
      side: side == null
          ? null
          : WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled) && !loading
                  ? BorderSide(color: c.border, width: 1.5)
                  : side,
            ),
      overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.12)),
      elevation: const WidgetStatePropertyAll(0),
      animationDuration: AppMotion.of(context, AppMotion.fast),
    );

    final content = _ButtonContent(
      label: label,
      icon: icon,
      loading: loading,
      color: fg,
      expand: expand,
    );

    final button = TextButton(
      style: style,
      onPressed: loading ? null : onPressed,
      child: content,
    );

    // One node for screen readers: the button's role and label, plus
    // "Loading…" while it is busy.
    return MergeSemantics(
      child: Semantics(
        value: loading ? AppLocalizations.of(context).stateLoading : null,
        child: expand
            ? SizedBox(width: double.infinity, child: button)
            : button,
      ),
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.loading,
    required this.color,
    required this.expand,
  });

  final String label;
  final IconData? icon;
  final bool loading;
  final Color color;
  final bool expand;

  // No LayoutBuilder here: dialogs size themselves with IntrinsicWidth,
  // and a LayoutBuilder can't report intrinsic sizes (a confirm dialog
  // failed to lay out; see test/design/dialog_intrinsics_test.dart).
  @override
  Widget build(BuildContext context) {
    final Widget row;
    if (expand) {
      // A full-width button (always given a width) keeps one line: a long
      // label scales down a little rather than being cut.
      row = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.sm),
            const SizedBox(width: AppSpace.s8),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1),
            ),
          ),
        ],
      );
    } else {
      // A content-sized button takes its label's width; in a tight spot
      // the label wraps to a second line. A Wrap works with or without a
      // width limit (a button in a Row has none).
      row = Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSize.sm),
            const SizedBox(width: AppSpace.s8),
          ],
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }
    if (!loading) return row;
    // Keep the label's size (and its semantics) under the spinner, so the
    // button does not jump when it starts loading.
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0, alwaysIncludeSemantics: true, child: row),
        SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: color),
        ),
      ],
    );
  }
}
