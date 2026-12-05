import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';

/// One tab of the [AppNavigationBar].
class AppNavDestination {
  const AppNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badgeCount,
    this.emphasized = false,
    this.key,
  });

  /// Outlined icon, and the filled one shown while selected.
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Unread count on the tab (Messages; not wired yet). Null or 0 hides it.
  final int? badgeCount;

  /// The central action (Publish): its icon sits in a teal pill.
  final bool emphasized;

  /// For tests (the phone test taps tabs by key).
  final Key? key;
}

/// The app's bottom navigation: Material 3 [NavigationBar] on the tokens.
/// White, a 1 px top border, labels always visible, a teal-tint pill
/// behind the selected icon, one emphasised central action, a badge slot.
/// A selection click (haptic) on every tab change.
///
/// Labels stay on one line: when the longest one (in bold) is wider than a
/// tab, all labels shrink by the same factor (narrow phones, large text).
/// Like Material's own bar, their text scale stops at 1.3.
class AppNavigationBar extends StatelessWidget {
  const AppNavigationBar({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<AppNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const double _maxLabelScale = 1.3;

  /// The text scale at which every label fits its tab.
  TextScaler _labelScaler(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: _maxLabelScale);
    final size = AppType.caption.fontSize!;
    final scale = scaler.scale(size) / size;
    final perTab = width / destinations.length - AppSpace.s8;
    var widest = 0.0;
    for (final d in destinations) {
      final painter = TextPainter(
        text: TextSpan(
          text: d.label,
          style: AppType.caption.copyWith(fontWeight: FontWeight.w700),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final fit = widest > perTab ? perTab / widest : 1.0;
    return TextScaler.linear(scale * fit);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: _labelScaler(context, constraints.maxWidth)),
        child: _bar(context),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          if (index != selectedIndex) HapticFeedback.selectionClick();
          onSelected(index);
        },
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              key: d.key,
              label: d.label,
              tooltip: '',
              icon: _icon(context, d, selected: false),
              selectedIcon: _icon(context, d, selected: true),
            ),
        ],
      ),
    );
  }

  Widget _icon(
    BuildContext context,
    AppNavDestination d, {
    required bool selected,
  }) {
    final c = context.colors;
    Widget icon = Icon(
      selected ? d.selectedIcon : d.icon,
      size: AppIconSize.md,
      color: d.emphasized ? c.onAction : null,
    );
    if (d.emphasized) {
      icon = Container(
        width: AppSpace.s48,
        height: AppSpace.s32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.action,
          borderRadius: AppRadius.fullAll,
        ),
        child: icon,
      );
    }
    final count = d.badgeCount ?? 0;
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: c.danger,
      textColor: c.onDanger,
      label: Text(
        '$count',
        style: AppType.caption.copyWith(
          color: c.onDanger,
          fontWeight: FontWeight.w700,
          fontFeatures: AppType.tabular,
          height: 1,
        ),
      ),
      child: icon,
    );
  }
}
