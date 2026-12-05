import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/formatters.dart';
import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/conversation.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import 'route_label.dart';
import 'state_views.dart';

/// A list of private conversations, newest activity first. Reloads live when
/// a message or a thread the user can see is added, and on pull-to-refresh.
/// Used by the inbox ("Mes messages") and by a driver's per-ride list.
class ConversationList extends StatefulWidget {
  const ConversationList({
    super.key,
    required this.load,
    required this.showRide,
    required this.emptyTitle,
    required this.emptyBody,
  });

  final Future<List<Conversation>> Function(ChatService chat) load;

  /// Show the ride on each row (the inbox mixes rides; a ride's own list
  /// already names it in the header).
  final bool showRide;
  final String emptyTitle;
  final String emptyBody;

  @override
  State<ConversationList> createState() => _ConversationListState();
}

class _ConversationListState extends State<ConversationList> {
  final _chat = ChatService();
  final String? _me = AuthService().currentUser?.id;
  List<Conversation>? _items;
  Object? _error;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = _chat.watchConversations(_load);
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) _chat.stopWatching(channel);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await widget.load(_chat);
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(Conversation c) async {
    await AppNav.openChat(
      context,
      rideId: c.rideId,
      passengerId: c.passengerId,
      preview: c,
    );
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <Conversation>[];
    return ListStateView(
      loading: _items == null && _error == null,
      error: _error,
      isEmpty: items.isEmpty,
      onRefresh: _load,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      skeletonItemHeight: 72,
      empty: StateView.empty(
        icon: Icons.forum_outlined,
        title: widget.emptyTitle,
        message: widget.emptyBody,
      ),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: context.colors.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 72,
                      color: AppColorsLight.divider,
                    ),
                  ConversationTile(
                    conversation: items[i],
                    currentUserId: _me,
                    showRide: widget.showRide,
                    onTap: () => _open(items[i]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One row: the other person, the ride, the booking status and the last
/// message with its time.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.currentUserId,
    required this.showRide,
    required this.onTap,
  });

  final Conversation conversation;
  final String? currentUserId;
  final bool showRide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final c = conversation;
    final name = otherPartyName(loc, c, currentUserId);
    final mine =
        c.lastMessageSenderId != null && c.lastMessageSenderId == currentUserId;
    final last = c.lastMessage;
    final preview = last == null
        ? loc.noMessagesYet
        : (mine ? loc.youPrefix(last) : last);
    return InkWell(
      key: ValueKey('conversation_${c.rideId}_${c.passengerId}'),
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppAvatar(
              name: name.isEmpty ? '?' : name,
              size: 44,
              imageUrl: c.otherAvatarUrl(currentUserId),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.body.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppColorsLight.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        fmt.messageTime(c.sortTime),
                        style: AppType.caption.copyWith(
                          color: AppColorsLight.muted,
                        ),
                      ),
                    ],
                  ),
                  if (showRide)
                    RouteLabel(
                      from: c.departure,
                      to: c.destination,
                      detail: fmt.rideDate(c.rideDate),
                      style: AppType.caption.copyWith(
                        color: AppColorsLight.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    preview,
                    // The message in its own direction, at the row's start.
                    textDirection: last == null
                        ? null
                        : Formats.directionOf(last),
                    textAlign: Directionality.of(context) == TextDirection.rtl
                        ? TextAlign.right
                        : TextAlign.left,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label.copyWith(
                      fontWeight: FontWeight.w400,
                      color: AppColorsLight.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _StatusBadge(status: c.bookingStatus),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String? status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (status) {
      'pending' => (AppColorsLight.warningContainer, AppColorsLight.warning),
      'accepted' || 'completed' => (
        AppColorsLight.secondaryContainer,
        AppColorsLight.secondary,
      ),
      'rejected' ||
      'cancelled' ||
      'expired' => (AppColorsLight.dangerContainer, AppColorsLight.danger),
      _ => (AppColorsLight.background, AppColorsLight.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        bookingStatusLabel(AppLocalizations.of(context), status),
        style: AppType.caption.copyWith(fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
