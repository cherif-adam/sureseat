import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';

/// The top app bar: a title on the surface colour, the theme's back button
/// (it mirrors in right-to-left), optional actions.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.bottom,
    this.centerTitle = true,
  });

  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final PreferredSizeWidget? bottom;
  final bool centerTitle;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      centerTitle: centerTitle,
      leading: leading,
      actions: actions,
      bottom: bottom,
    );
  }
}

/// How high a card sits: flat (a border), resting or raised.
enum AppCardElevation { flat, resting, raised }

/// A card: surface colour, 12 dp corners, a 1 px border (flat, the
/// default) or a resting/raised shadow, and an ink ripple when tappable (no
/// scale transform).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsetsDirectional.all(AppSpace.s16),
    this.margin,
    this.elevation = AppCardElevation.flat,
    this.color,
    this.borderColor,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final AppCardElevation elevation;

  /// Defaults to the surface colour.
  final Color? color;

  /// A border, e.g. to highlight a selected card; flat cards have one.
  final Color? borderColor;

  /// Read by screen readers in place of the card's content, for a card
  /// that is one tappable thing.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shadows = switch (elevation) {
      AppCardElevation.flat => const <BoxShadow>[],
      AppCardElevation.resting => AppElevation.level1,
      AppCardElevation.raised => AppElevation.level2,
    };
    final border =
        borderColor ?? (elevation == AppCardElevation.flat ? c.border : null);

    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = InkWell(onTap: onTap, child: content);
    }
    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.mdAll,
        boxShadow: shadows,
      ),
      child: Material(
        color: color ?? c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
    if (semanticLabel != null) {
      card = Semantics(
        label: semanticLabel,
        button: onTap != null,
        excludeSemantics: true,
        child: card,
      );
    }
    if (margin != null) card = Padding(padding: margin!, child: card);
    return card;
  }
}

/// A row in a list or a settings group: a leading icon in a tinted square,
/// a title, an optional subtitle, and a trailing widget (a chevron that
/// points the reading direction when tappable and nothing else is given).
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;

  /// Replaces [icon], e.g. an [AppAvatar].
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Red title and icon (sign out, delete).
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = destructive ? c.danger : c.primary;
    final lead =
        leading ??
        (icon == null
            ? null
            : Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: destructive ? c.dangerContainer : c.primaryContainer,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(icon, size: 20, color: tint),
              ));
    final trail =
        trailing ??
        (onTap == null
            ? null
            : Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: c.muted,
              ));

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.minTouch + 8),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s16,
            vertical: AppSpace.s8,
          ),
          child: Row(
            children: [
              if (lead != null) ...[
                ExcludeSemantics(child: lead),
                const SizedBox(width: AppSpace.s12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppType.body.copyWith(
                        color: destructive ? c.danger : c.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: AppType.caption.copyWith(color: c.muted),
                      ),
                  ],
                ),
              ),
              if (trail != null) ...[
                const SizedBox(width: AppSpace.s8),
                ExcludeSemantics(excluding: trailing == null, child: trail),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The small capitalised label above a group of cards (Profile's
/// "COMPTE", Edit profile's sections): a heading for screen readers.
class AppSectionLabel extends StatelessWidget {
  const AppSectionLabel(this.label, {super.key, this.first = false});

  final String label;

  /// The first label of a screen sits closer to the top.
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpace.s4,
        first ? AppSpace.s8 : AppSpace.s24,
        AppSpace.s4,
        AppSpace.s8,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: AppType.caption.copyWith(
            color: context.colors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// How an [AppNotice] reads: neutral information or a caution.
enum AppNoticeTone { info, warning }

/// A short note inside a screen or sheet: an icon and one or two lines on a
/// tinted, rounded surface (12 dp). Not tappable; for a message the user
/// must act on, use a dialog.
class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    required this.message,
    this.tone = AppNoticeTone.info,
    this.icon,
  });

  final String message;
  final AppNoticeTone tone;

  /// Defaults to an info or warning icon by [tone].
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (background, foreground) = switch (tone) {
      AppNoticeTone.info => (c.primaryContainer, c.onPrimaryContainer),
      AppNoticeTone.warning => (c.warningContainer, c.warning),
    };
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.s12,
        vertical: AppSpace.s12,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.mdAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(
              icon ??
                  (tone == AppNoticeTone.info
                      ? Icons.info_outline_rounded
                      : Icons.science_outlined),
              size: AppIconSize.sm,
              color: foreground,
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Text(
              message,
              style: AppType.caption.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// A divider with an optional word in the middle ("or").
class AppDivider extends StatelessWidget {
  const AppDivider({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (label == null) return const Divider();
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.s12,
          ),
          child: Text(label!, style: AppType.caption.copyWith(color: c.muted)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
