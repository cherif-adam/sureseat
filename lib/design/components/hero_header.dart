import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/system_bars.dart';
import 'route_motif.dart';

/// The navy hero at the top of a key screen (Login, Search, Profile): the
/// brand gradient from edge to edge, under a status bar with light icons,
/// with the faint route motif behind [child].
///
/// Brand depth lives only here; the rest of the screen is the calm canvas.
/// Content gets the hero's side padding (20 dp) and the status bar's
/// height on top of [padding].
class HeroHeader extends StatelessWidget {
  const HeroHeader({
    super.key,
    required this.child,
    this.motif = MotifPlacement.end,
    this.showMotif = true,
    this.padding = const EdgeInsetsDirectional.fromSTEB(
      AppSpace.hero,
      AppSpace.s16,
      AppSpace.hero,
      AppSpace.s24,
    ),
    this.minHeight = 0,
  });

  final Widget child;
  final MotifPlacement motif;
  final bool showMotif;
  final EdgeInsetsGeometry padding;

  /// The hero is at least this tall (status bar included), and grows with
  /// its content (large text).
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion(
      value: AppSystemBars.onHero,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: c.heroGradient),
        child: Stack(
          children: [
            if (showMotif)
              Positioned.fill(child: RouteMotif.hero(placement: motif)),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: minHeight,
                minWidth: double.infinity,
              ),
              child: Padding(
                padding: padding.add(EdgeInsets.only(top: top)),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
