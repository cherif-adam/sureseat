import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/motion.dart';
import '../tokens/typography.dart';
import 'app_badges.dart';
import 'app_button.dart';

/// Opens a modal bottom sheet with SureSeat's look: drag handle, 20 dp top
/// corners, an optional title, safe-area and keyboard padding.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
}) {
  return showModalBottomSheet<T>(
    context: context,
    // Over the tab bar too, so no tab can be tapped behind the sheet.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: AnimationStyle(
      duration: AppMotion.of(context, AppMotion.slow),
      reverseDuration: AppMotion.of(context, AppMotion.medium),
    ),
    builder: (context) => AppSheet(title: title, child: builder(context)),
  );
}

/// The body of a bottom sheet: title and content, padded for the keyboard.
class AppSheet extends StatelessWidget {
  const AppSheet({super.key, this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppSpace.s24,
        end: AppSpace.s24,
        bottom: AppSpace.s24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Semantics(
              header: true,
              child: Text(
                title!,
                style: AppType.heading.copyWith(color: c.onSurface),
              ),
            ),
            const SizedBox(height: AppSpace.s16),
          ],
          Flexible(child: child),
        ],
      ),
    );
  }
}

/// A confirmation dialog. Returns true when the user confirms.
/// [destructive] makes the confirm button red (delete, sign out).
Future<bool> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = false,
  IconData? icon,
  Key? confirmKey,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      message: message,
      icon: icon,
      destructive: destructive,
      actions: [
        AppButton.text(
          label: cancelLabel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        destructive
            ? AppButton.danger(
                key: confirmKey,
                label: confirmLabel,
                expand: false,
                onPressed: () => Navigator.of(context).pop(true),
              )
            : AppButton.primary(
                key: confirmKey,
                label: confirmLabel,
                expand: false,
                onPressed: () => Navigator.of(context).pop(true),
              ),
      ],
    ),
  );
  return result ?? false;
}

/// A dialog: optional icon, title, message and actions at the end.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.message,
    required this.actions,
    this.icon,
    this.destructive = false,
  });

  final String title;
  final String message;
  final List<Widget> actions;
  final IconData? icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      icon: icon == null
          ? null
          : Icon(icon, color: destructive ? c.danger : c.primary, size: 32),
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.s16,
        0,
        AppSpace.s16,
        AppSpace.s16,
      ),
      actionsAlignment: MainAxisAlignment.end,
      actions: actions,
    );
  }
}

/// Floating snack bars with an icon that says what kind of message it is.
abstract final class AppSnackbar {
  static (Color, Color) _colors(AppColors c, StatusTone tone) => switch (tone) {
    StatusTone.success => (c.success, c.onSuccess),
    StatusTone.danger => (c.danger, c.onDanger),
    StatusTone.warning => (c.warning, c.onWarning),
    StatusTone.neutral || StatusTone.info => (c.primary, c.onPrimary),
  };

  static Widget _content(String message, StatusTone tone, Color fg) => Row(
    children: [
      Icon(StatusBadge.defaultIcon(tone), color: fg, size: 20),
      const SizedBox(width: AppSpace.s12),
      Expanded(
        child: Text(message, style: AppType.body.copyWith(color: fg)),
      ),
    ],
  );

  static void show(
    BuildContext context,
    String message, {
    StatusTone tone = StatusTone.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final (bg, fg) = _colors(context.colors, tone);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: bg,
        content: _content(message, tone, fg),
        action: actionLabel == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: fg,
                onPressed: onAction ?? () {},
              ),
      ),
    );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, tone: StatusTone.success);

  static void error(BuildContext context, String message) =>
      show(context, message, tone: StatusTone.danger);
}

/// A snack bar drawn in place, for the gallery and golden tests.
class AppSnackbarPreview extends StatelessWidget {
  const AppSnackbarPreview({
    super.key,
    required this.message,
    this.tone = StatusTone.info,
  });

  final String message;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = AppSnackbar._colors(context.colors, tone);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.mdAll,
        boxShadow: AppElevation.level2,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s12,
        ),
        child: AppSnackbar._content(message, tone, fg),
      ),
    );
  }
}
