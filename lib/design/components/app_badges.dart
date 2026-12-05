import 'package:flutter/material.dart';

import '../tokens/colors.dart';
import '../tokens/layout.dart';
import '../tokens/typography.dart';

/// The meaning of a status badge. Each tone has its own icon too, so the
/// state is never told by colour alone (WCAG 1.4.1).
enum StatusTone { neutral, info, success, warning, danger }

/// A status: an icon and a word on a tinted pill ("Accepted", "Full").
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final StatusTone tone;

  /// Overrides the tone's default icon.
  final IconData? icon;

  static IconData defaultIcon(StatusTone tone) => switch (tone) {
    StatusTone.neutral => Icons.remove_circle_outline_rounded,
    StatusTone.info => Icons.info_outline_rounded,
    StatusTone.success => Icons.check_circle_outline_rounded,
    StatusTone.warning => Icons.schedule_rounded,
    StatusTone.danger => Icons.cancel_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (Color bg, Color fg) = switch (tone) {
      StatusTone.neutral => (c.background, c.onSurfaceVariant),
      StatusTone.info => (c.primaryContainer, c.onPrimaryContainer),
      StatusTone.success => (c.successContainer, c.success),
      StatusTone.warning => (c.warningContainer, c.warning),
      StatusTone.danger => (c.dangerContainer, c.danger),
    };
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.s8,
        AppSpace.s2,
        AppSpace.s12,
        AppSpace.s2,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.fullAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? defaultIcon(tone), size: 14, color: fg),
          const SizedBox(width: AppSpace.s4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round avatar: the person's photo when there is one, else their
/// initials (also while the photo loads, or if it can't be loaded).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.size = 40,
    this.onPrimary = false,
    this.imageUrl,
  });

  final String name;
  final double size;

  /// users.avatar_url, or null.
  final String? imageUrl;

  /// Light-on-navy colours, for a header with the brand gradient.
  final bool onPrimary;

  /// Up to two initials: first letters of the first and last words.
  /// Works for Arabic names too (Arabic has no case, so it is kept as is).
  /// Words that don't start with a letter are skipped ("Nour (demo)" → N).
  static String initials(String name) {
    final letter = RegExp(r'^\p{L}', unicode: true);
    final words = name.trim().split(RegExp(r'\s+')).where(letter.hasMatch);
    if (words.isEmpty) return '?';
    String first(String w) => String.fromCharCodes(w.runes.take(1));
    final a = first(words.first);
    final b = words.length > 1 ? first(words.last) : '';
    // Arabic letters would join into a pseudo-word: keep them apart with
    // a zero-width non-joiner.
    final arabic = RegExp(r'[؀-ۿ]');
    final joiner = arabic.hasMatch(a) && arabic.hasMatch(b) ? '‌' : '';
    return (a + joiner + b).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initialsCircle = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onPrimary
            ? c.onPrimary.withValues(alpha: 0.16)
            : c.primaryContainer,
        border: onPrimary
            ? Border.all(color: c.onPrimary.withValues(alpha: 0.4), width: 2)
            : null,
      ),
      child: Text(
        initials(name),
        style: (size >= 64 ? AppType.title : AppType.label).copyWith(
          color: onPrimary ? c.onPrimary : c.primary,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return ExcludeSemantics(child: initialsCircle);
    }
    return ExcludeSemantics(
      child: ClipOval(
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : initialsCircle,
          errorBuilder: (context, error, stack) => initialsCircle,
        ),
      ),
    );
  }
}
