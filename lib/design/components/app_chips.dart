import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';

/// A small read-only chip: a fact about a ride ("2 seats", "Daily").
class AppChip extends StatelessWidget {
  const AppChip({super.key, required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s4,
      ),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: c.onSurfaceVariant),
            const SizedBox(width: AppSpace.s4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label.copyWith(color: c.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

/// A chip that filters a list (time of day, a city). Selected: navy tint
/// with a check mark, so the state never relies on colour alone.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FilterChip(
      label: Text(label),
      avatar: icon == null || selected ? null : Icon(icon, size: 18),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: true,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      labelStyle: AppType.label.copyWith(
        color: selected ? c.onPrimaryContainer : c.onSurfaceVariant,
      ),
      side: BorderSide(color: selected ? c.primary : c.borderStrong),
      backgroundColor: c.surface,
      selectedColor: c.primaryContainer,
      checkmarkColor: c.primary,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.smAll),
    );
  }
}
