import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/motion.dart';
import '../tokens/typography.dart';

/// One choice of a [SegmentedControl].
class Segment<T> {
  const Segment({required this.value, required this.label, this.key});

  final T value;
  final String label;

  /// For tests (the phone test taps segments by key).
  final Key? key;
}

/// Two or three mutually exclusive views of one screen ("Passenger /
/// Driver"): a pill track with a white thumb that slides to the selected
/// segment, whose label turns teal (an active state).
///
/// 48 dp tall; each segment is a button with a selected state for screen
/// readers. The thumb slides along the reading direction, and jumps when
/// the system asks for reduced motion.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  }) : assert(segments.length >= 2);

  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  static const double _inset = AppSpace.s4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final index = segments.indexWhere((s) => s.value == selected);
    final n = segments.length;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpace.minTouch),
      padding: const EdgeInsetsDirectional.all(_inset),
      decoration: BoxDecoration(
        color: c.divider,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: c.border),
      ),
      child: Stack(
        children: [
          if (index >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                alignment: AlignmentDirectional(
                  n == 1 ? 0 : -1 + 2 * index / (n - 1),
                  0,
                ),
                duration: AppMotion.of(context, AppMotion.medium),
                curve: AppMotion.standard,
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(color: c.border),
                    ),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: _SegmentButton(
                    key: segments[i].key,
                    label: segments[i].label,
                    selected: i == index,
                    onTap: () {
                      if (i != index) onChanged(segments[i].value);
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpace.minTouch - 2 * SegmentedControl._inset,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.s12,
                vertical: AppSpace.s4,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.label.copyWith(
                  color: selected ? c.action : c.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
