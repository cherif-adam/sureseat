import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';
import 'app_badges.dart';

enum RideCardVariant {
  /// In lists: route, price, driver and seats, with an optional row of
  /// actions.
  compact,

  /// On its own (the ride's sheet): the day on top and the description.
  detailed,
}

/// A ride offer: a vertical timeline on the
/// start side (departure time and city, a dotted line, arrival time and
/// city), the price large on the end side with "per seat", and a bottom row
/// with the driver's initials, first name and seats.
///
/// Time and price are the strongest elements, in tabular figures. Shows
/// only what the ride says: no arrival time until rides have one, no rating.
/// The whole card is one tappable surface (ink ripple); screen readers hear
/// [semanticLabel], then the [actions] as separate buttons.
class RideCard extends StatelessWidget {
  const RideCard({
    super.key,
    required this.departureTime,
    required this.from,
    required this.to,
    required this.price,
    required this.priceCaption,
    required this.driverName,
    required this.seatsLabel,
    required this.semanticLabel,
    this.driverAvatarUrl,
    this.arrivalTime,
    this.seatsFull = false,
    this.dateLabel,
    this.tags = const <Widget>[],
    this.description,
    this.actions,
    this.onTap,
    this.variant = RideCardVariant.compact,
  });

  final String departureTime;
  final String from;
  final String to;

  /// Shown when known; rides have no arrival time yet.
  final String? arrivalTime;

  /// The formatted price ("12 DT") and its caption ("per seat").
  final String price;
  final String priceCaption;

  /// The driver's full name: the card shows the first name and initials.
  /// The driver's photo; initials when null (or while it loads).
  final String? driverAvatarUrl;

  final String driverName;

  /// "3 seats" or "Full"; [seatsFull] draws it as a warning with an icon.
  final String seatsLabel;
  final bool seatsFull;

  /// The ride's day ("Tomorrow"), on top of the detailed variant.
  final String? dateLabel;

  /// Small badges above the route (a daily ride).
  final List<Widget> tags;

  /// The driver's words, in the detailed variant.
  final String? description;

  /// A compact row of buttons under the card's content (book, contact).
  final Widget? actions;
  final VoidCallback? onTap;
  final RideCardVariant variant;

  /// Everything the card shows, read as one sentence.
  final String semanticLabel;

  /// Whether the time, the rail, the cities' longest word and the price
  /// fit on one line of [width] at the current text size.
  bool _fitsBeside(BuildContext context, double width) {
    double measure(String text, TextStyle style) =>
        _textWidth(context, text, style);

    final time = measure(departureTime, _Timeline.timeStyle);
    // The longest word of the two cities must fit on its line (a city
    // name is never broken inside a word).
    final cityStyle = AppType.body.copyWith(fontWeight: FontWeight.w500);
    final city = '$from $to'
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => measure(w, cityStyle))
        .fold(0.0, (a, b) => a > b ? a : b);
    final priceWidth = [
      measure(price, _Price.priceStyle),
      measure(priceCaption, AppType.caption),
    ].reduce((a, b) => a > b ? a : b);
    // time · gap · rail · gap · a city word · gap · price
    return time + AppSpace.s12 * 4 + city + priceWidth <= width;
  }

  /// The usual height of a compact card, for the skeletons that stand in
  /// for a list of them.
  static const double compactHeight = AppSpace.s48 * 3 + AppSpace.s32;

  /// The first word of a name ("Sami" for "Sami Ben Ali").
  static String firstName(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    return words.first.isEmpty ? name : words.first;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final detailed = variant == RideCardVariant.detailed;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((detailed && dateLabel != null) || tags.isNotEmpty) ...[
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (detailed && dateLabel != null)
                Text(dateLabel!, style: AppType.label.copyWith(color: c.muted)),
              ...tags,
            ],
          ),
          const SizedBox(height: AppSpace.s12),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final timeline = _Timeline(
              departureTime: departureTime,
              arrivalTime: arrivalTime,
              from: from,
              to: to,
            );
            // Side by side when the cities keep room for a word; with large
            // text or a narrow phone, the price goes under the route.
            if (_fitsBeside(context, constraints.maxWidth)) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: timeline),
                  const SizedBox(width: AppSpace.s12),
                  _Price(price: price, caption: priceCaption),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                timeline,
                const SizedBox(height: AppSpace.s8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _Price(price: price, caption: priceCaption),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpace.s12),
        Divider(height: 1, thickness: 1, color: c.divider),
        const SizedBox(height: AppSpace.s12),
        _DriverRow(
          driverName: driverName,
          avatarUrl: driverAvatarUrl,
          seatsLabel: seatsLabel,
          seatsFull: seatsFull,
          large: detailed,
        ),
        if (detailed && description != null && description!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.s12),
            child: Text(
              description!.trim(),
              style: AppType.body.copyWith(color: c.onSurfaceVariant),
            ),
          ),
      ],
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: semanticLabel,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdAll,
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.s16,
              AppSpace.s16,
              AppSpace.s16,
              AppSpace.s12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeSemantics(child: info),
                if (actions != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: actions!,
                  ),
                ] else
                  const SizedBox(height: AppSpace.s4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _widths = <String, double>{};

/// [text]'s width on one line at the current text size. Cards scroll in
/// and out of a list, so each text is measured once.
double _textWidth(BuildContext context, String text, TextStyle style) {
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final key =
      '$text|${style.fontSize}|${style.fontWeight}|'
      '${scaler.scale(1)}|$direction';
  final known = _widths[key];
  if (known != null) return known;
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  if (_widths.length > 512) _widths.clear();
  return _widths[key] = width;
}

/// Departure and arrival: times in a column, a rail with two pins and a
/// dotted line, the cities. The cities set the height; the times and the
/// rail are placed beside them (no intrinsic layout, cheap in a list).
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.departureTime,
    required this.arrivalTime,
    required this.from,
    required this.to,
  });

  final String departureTime;
  final String? arrivalTime;
  final String from;
  final String to;

  static final TextStyle timeStyle = AppType.heading.copyWith(
    fontWeight: FontWeight.w700,
    fontFeatures: AppType.tabular,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final timeStyle = _Timeline.timeStyle.copyWith(color: c.onSurface);
    final cityStyle = AppType.body.copyWith(
      color: c.onSurface,
      fontWeight: FontWeight.w500,
    );
    // The pins sit on the middle of each city's first line.
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(cityStyle.fontSize!) *
        cityStyle.height!;
    final timeOffset =
        (lineHeight -
                MediaQuery.textScalerOf(context).scale(timeStyle.fontSize!) *
                    timeStyle.height!)
            .clamp(-AppSpace.s8, AppSpace.s8) /
        2;

    final arrival = arrivalTime;
    final timeWidth =
        [
          _textWidth(context, departureTime, _Timeline.timeStyle),
          if (arrival != null)
            _textWidth(context, arrival, _Timeline.timeStyle),
        ].reduce((a, b) => a > b ? a : b) +
        1;
    const gap = AppSpace.s12;
    final railStart = timeWidth + gap;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: railStart + AppSpace.s12 + gap,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(from, style: cityStyle),
              const SizedBox(height: AppSpace.s16),
              Text(to, style: cityStyle),
            ],
          ),
        ),
        PositionedDirectional(
          start: 0,
          top: timeOffset,
          child: Text(departureTime, style: timeStyle),
        ),
        if (arrival != null)
          PositionedDirectional(
            start: 0,
            bottom: -timeOffset,
            child: Text(arrival, style: timeStyle),
          ),
        PositionedDirectional(
          start: railStart,
          top: 0,
          bottom: 0,
          width: AppSpace.s12,
          child: CustomPaint(
            painter: _RailPainter(
              start: c.accent,
              end: c.primary,
              line: c.borderStrong,
              surface: c.surface,
              pinCenter: lineHeight / 2,
            ),
          ),
        ),
      ],
    );
  }
}

/// A ring at the departure, a filled dot at the arrival, dots between.
class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.start,
    required this.end,
    required this.line,
    required this.surface,
    required this.pinCenter,
  });

  final Color start;
  final Color end;
  final Color line;
  final Color surface;
  final double pinCenter;

  @override
  void paint(Canvas canvas, Size size) {
    const r = 5.0;
    final x = size.width / 2;
    final top = Offset(x, pinCenter);
    final bottom = Offset(x, size.height - pinCenter);
    final dots = Paint()..color = line;
    for (var y = top.dy + r * 2.4; y <= bottom.dy - r * 2; y += 6) {
      canvas.drawCircle(Offset(x, y), 1.4, dots);
    }
    canvas.drawCircle(top, r, Paint()..color = start);
    canvas.drawCircle(top, r * 0.45, Paint()..color = surface);
    canvas.drawCircle(bottom, r, Paint()..color = end);
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.start != start ||
      old.end != end ||
      old.line != line ||
      old.surface != surface ||
      old.pinCenter != pinCenter;
}

class _Price extends StatelessWidget {
  const _Price({required this.price, required this.caption});

  final String price;
  final String caption;

  static final TextStyle priceStyle = AppType.title.copyWith(
    fontFeatures: AppType.tabular,
    height: 1.2,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(price, style: priceStyle.copyWith(color: c.onSurface)),
        Text(caption, style: AppType.caption.copyWith(color: c.muted)),
      ],
    );
  }
}

class _DriverRow extends StatelessWidget {
  const _DriverRow({
    required this.driverName,
    required this.avatarUrl,
    required this.seatsLabel,
    required this.seatsFull,
    required this.large,
  });

  final String driverName;
  final String? avatarUrl;
  final String seatsLabel;
  final bool seatsFull;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        AppAvatar(
          name: driverName,
          size: large ? AppSpace.s40 : AppSpace.s32,
          imageUrl: avatarUrl,
        ),
        const SizedBox(width: AppSpace.s8),
        // The name takes what the seats leave, so they sit at the end.
        Expanded(
          child: Text(
            RideCard.firstName(driverName),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.label.copyWith(color: c.onSurface),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        StatusBadge(
          label: seatsLabel,
          tone: seatsFull ? StatusTone.danger : StatusTone.neutral,
          icon: seatsFull ? Icons.block_outlined : Icons.event_seat_outlined,
        ),
      ],
    );
  }
}
