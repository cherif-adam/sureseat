import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';

/// A white card that floats over the canvas or the bottom of a hero (the
/// search card, the profile's activity card): 20 dp corners, a 1 px border
/// and the one soft shadow of the design system ([AppElevation.floating]).
/// Ink ripples of rows inside it are clipped to its shape.
class FloatingCard extends StatelessWidget {
  const FloatingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsetsDirectional.all(AppSpace.s16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: AppRadius.lgAll,
        boxShadow: AppElevation.floating,
      ),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: c.border),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
