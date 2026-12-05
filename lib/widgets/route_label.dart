import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// A route, "Tunis → Sousse", drawn with an arrow icon instead of the "→"
/// character: the icon mirrors in Arabic, so the route reads right to left.
/// Screen readers hear "de Tunis à Sousse".
class RouteLabel extends StatelessWidget {
  const RouteLabel({
    super.key,
    required this.from,
    required this.to,
    this.detail,
    this.style,
    this.maxLines = 1,
  });

  final String from;
  final String to;

  /// Shown after the route as " · detail" (the ride's day, its time).
  final String? detail;

  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final textStyle = DefaultTextStyle.of(context).style.merge(style);
    final route = loc.routeFromTo(from, to);
    // In Arabic, each town is a Unicode isolate: two Latin names (stored
    // text) would otherwise join into one left-to-right run around the
    // arrow and read as the opposite trip.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String town(String name) => rtl ? '\u2068$name\u2069' : name;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: town(from)),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: (textStyle.fontSize ?? 14) * 0.95,
                color: textStyle.color,
              ),
            ),
          ),
          TextSpan(text: town(to)),
          if (detail != null) TextSpan(text: ' · $detail'),
        ],
      ),
      style: textStyle,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: detail == null ? route : '$route, $detail',
    );
  }
}
