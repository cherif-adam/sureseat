import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';

/// Where the hero motif's curve runs, so it stays clear of the hero's text.
enum MotifPlacement {
  /// From the lower middle to the top end corner: behind start-aligned
  /// text, the curve stays on the end side (Search, Profile).
  end,

  /// An arch from the bottom start corner, over the top (hidden behind a
  /// logo or an avatar) to the end side: around a centred block (Login).
  around,

  /// A short route in the top end corner, beside a centred avatar and
  /// name (Profile).
  corner,
}

/// SureSeat's brand motif: a gently curved dotted route from a start pin to
/// an end pin, drawn with a [CustomPainter] (no image assets).
///
/// - [RouteMotif.hero]: large and faint (the `heroMotif` token, white at
///   7 %), behind a hero header's content. Never behind body text.
/// - [RouteMotif.illustration]: small, for empty, error and offline states:
///   a teal start pin, a navy end pin, a warm sand blob behind, and the
///   state's icon in a badge on the route.
///
/// Both mirror in right-to-left (the route starts on the right in Arabic)
/// and are painted once behind a [RepaintBoundary].
class RouteMotif extends StatelessWidget {
  const RouteMotif.hero({super.key, this.placement = MotifPlacement.end})
    : _illustration = false,
      icon = null,
      sand = false;

  const RouteMotif.illustration({super.key, this.icon, this.sand = true})
    : _illustration = true,
      placement = MotifPlacement.around;

  final bool _illustration;
  final MotifPlacement placement;

  /// Illustration only: the state's icon, in a badge in the middle.
  final IconData? icon;

  /// Illustration only: the warm sand blob behind the route.
  final bool sand;

  /// The illustration's size (dp).
  static const Size illustrationSize = Size(168, 112);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mirrored = Directionality.of(context) == TextDirection.rtl;
    if (!_illustration) {
      return ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: RouteMotifPainter(
              line: c.heroMotif,
              startPin: c.heroMotif,
              endPin: c.heroMotif,
              mirrored: mirrored,
              points: switch (placement) {
                MotifPlacement.end => RouteMotifPainter.endPoints,
                MotifPlacement.around => RouteMotifPainter.aroundPoints,
                MotifPlacement.corner => RouteMotifPainter.cornerPoints,
              },
              dotRadius: 3,
              dotSpacing: 13,
              pinRadius: 11,
            ),
          ),
        ),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.fromSize(
        size: illustrationSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: RouteMotifPainter(
                    line: c.borderStrong,
                    startPin: c.accent,
                    endPin: c.primary,
                    blob: sand ? c.sand : null,
                    mirrored: mirrored,
                    points: RouteMotifPainter.illustrationPoints,
                    dotRadius: 2,
                    dotSpacing: 8,
                    pinRadius: 9,
                  ),
                ),
              ),
            ),
            if (icon != null)
              Container(
                width: AppSpace.s48,
                height: AppSpace.s48,
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.border),
                ),
                child: Icon(icon, size: AppIconSize.md, color: c.primary),
              ),
          ],
        ),
      ),
    );
  }
}

/// Paints the route: an optional blob, a dotted cubic curve between two
/// points, a ring at the start and a map pin at the end. Points are
/// fractions of the paint box, for left to right; [mirrored] flips them.
class RouteMotifPainter extends CustomPainter {
  RouteMotifPainter({
    required this.line,
    required this.startPin,
    required this.endPin,
    required this.mirrored,
    required this.points,
    required this.dotRadius,
    required this.dotSpacing,
    required this.pinRadius,
    this.blob,
  });

  /// Start, first control point, second control point, end.
  static const endPoints = [
    Offset(0.46, 0.92),
    Offset(0.62, 0.30),
    Offset(0.80, 0.86),
    Offset(0.90, 0.20),
  ];
  static const aroundPoints = [
    Offset(0.06, 0.92),
    Offset(0.08, 0.06),
    Offset(0.92, 0.06),
    Offset(0.91, 0.64),
  ];
  static const cornerPoints = [
    Offset(0.70, 0.40),
    Offset(0.74, 0.08),
    Offset(0.84, 0.44),
    Offset(0.92, 0.12),
  ];
  static const illustrationPoints = [
    Offset(0.14, 0.78),
    Offset(0.40, 0.10),
    Offset(0.60, 0.98),
    Offset(0.86, 0.30),
  ];

  final Color line;
  final Color startPin;
  final Color endPin;
  final Color? blob;
  final bool mirrored;
  final List<Offset> points;
  final double dotRadius;
  final double dotSpacing;
  final double pinRadius;

  Offset _at(Offset f, Size size) =>
      Offset((mirrored ? 1 - f.dx : f.dx) * size.width, f.dy * size.height);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final blob = this.blob;
    if (blob != null) {
      final rect = Rect.fromLTWH(
        size.width * 0.06,
        size.height * 0.08,
        size.width * 0.88,
        size.height * 0.84,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
        Paint()..color = blob,
      );
    }

    final start = _at(points[0], size);
    final end = _at(points[3], size);
    final curve = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        _at(points[1], size).dx,
        _at(points[1], size).dy,
        _at(points[2], size).dx,
        _at(points[2], size).dy,
        end.dx,
        end.dy,
      );

    // Dots along the curve, leaving room around the two pins.
    final dots = Paint()..color = line;
    for (final metric in curve.computeMetrics()) {
      final from = pinRadius * 1.8;
      final to = metric.length - pinRadius * 1.2;
      for (var d = from; d <= to; d += dotSpacing) {
        final tangent = metric.getTangentForOffset(d);
        if (tangent != null) {
          canvas.drawCircle(tangent.position, dotRadius, dots);
        }
      }
    }

    // Start: a ring.
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: start, radius: pinRadius)),
        Path()
          ..addOval(Rect.fromCircle(center: start, radius: pinRadius * 0.45)),
      ),
      Paint()..color = startPin,
    );

    // End: a map pin whose tip sits on the end point.
    final r = pinRadius;
    final head = Offset(end.dx, end.dy - r * 1.6);
    final pin = Path()
      ..moveTo(end.dx, end.dy)
      ..quadraticBezierTo(
        end.dx - r * 1.05,
        head.dy + r * 0.6,
        end.dx - r,
        head.dy,
      )
      ..arcToPoint(
        Offset(end.dx + r, head.dy),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..quadraticBezierTo(end.dx + r * 1.05, head.dy + r * 0.6, end.dx, end.dy)
      ..close();
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        pin,
        Path()..addOval(Rect.fromCircle(center: head, radius: r * 0.42)),
      ),
      Paint()..color = endPin,
    );
  }

  @override
  bool shouldRepaint(RouteMotifPainter old) =>
      old.line != line ||
      old.startPin != startPin ||
      old.endPin != endPin ||
      old.blob != blob ||
      old.mirrored != mirrored ||
      old.points != points ||
      old.dotRadius != dotRadius ||
      old.dotSpacing != dotSpacing ||
      old.pinRadius != pinRadius;
}
