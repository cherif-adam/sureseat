import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/formatters.dart';
import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/conversation.dart';
import '../models/message.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../widgets/route_label.dart';
import '../widgets/state_views.dart';
import '../widgets/trust_actions.dart';

/// Private conversation between one passenger and the driver of one ride.
///
/// Opened by the passenger from a ride ("Contact") or History, and by the
/// driver from a ride's message list, the inbox or a booking request. The
/// thread is created in the database with the first message.
class ChatScreen extends StatefulWidget {
  final String rideId;
  final String passengerId;

  /// Optional: what is already known about the thread (names, ride), shown
  /// while the real data loads.
  final Conversation? preview;

  const ChatScreen({
    super.key,
    required this.rideId,
    required this.passengerId,
    this.preview,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _chatService = ChatService();
  final _authService = AuthService();
  final _messageController = TextEditingController();
  Conversation? _thread;
  Stream<List<Message>>? _messagesStream;
  String? _currentUserId;
  bool _loading = true;
  bool _sending = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _currentUserId = _authService.currentUser?.id;
    _thread = widget.preview;
    _load();
  }

  Future<void> _load() async {
    try {
      final thread = await _chatService.openThread(
        rideId: widget.rideId,
        passengerId: widget.passengerId,
      );
      if (!mounted) return;
      setState(() {
        _thread = thread;
        _loading = false;
        _loadError = null;
        if (thread.id != null) {
          _messagesStream = _listen(thread.id!).stream;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e;
      });
    }
  }

  ({Stream<List<Message>> stream, Future<void> firstEvent}) _listen(
    String conversationId,
  ) => withFirstEvent(_chatService.listenToMessages(conversationId));

  /// Pull-to-refresh and retry: subscribe to the messages again (or open
  /// the thread again if that is what failed).
  Future<void> _refreshMessages() {
    final id = _thread?.id;
    if (id == null || _messagesStream == null) return _load();
    final next = _listen(id);
    setState(() => _messagesStream = next.stream);
    return next.firstEvent.timeout(refreshTimeout, onTimeout: () {});
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  /// The driver deleted their account: the thread can be read, not
  /// answered (the server refuses it too, migration 0006).
  bool get _closed => _thread != null && _thread!.driverId.isEmpty;

  /// The database's limit on one message (migration 0006).
  static const maxMessage = 1000;

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    final thread = _thread;
    if (text.isEmpty ||
        _currentUserId == null ||
        thread == null ||
        _sending ||
        _closed) {
      return;
    }
    setState(() => _sending = true);
    try {
      var id = thread.id;
      if (id == null) {
        final newId = await _chatService.startThread(
          rideId: widget.rideId,
          passengerId: widget.passengerId,
        );
        id = newId;
        if (!mounted) return;
        setState(() {
          _thread = thread.withId(newId);
          _messagesStream = _listen(newId).stream;
        });
      }
      await _chatService.sendMessage(
        conversationId: id,
        senderId: _currentUserId!,
        content: text,
      );
      _messageController.clear();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColorsLight.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          _buildMessageInput(),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final stream = _messagesStream;
    if (stream == null) {
      // The thread is loading, failed to load, or has no message yet.
      return ListStateView(
        loading: _loading,
        error: _loadError,
        isEmpty: true,
        onRefresh: _refreshMessages,
        skeletonItemHeight: 52,
        empty: _buildEmptyState(),
        child: const SizedBox.shrink(),
      );
    }
    return StreamBuilder<List<Message>>(
      stream: stream,
      builder: (context, snapshot) {
        final messages = snapshot.data ?? [];
        return ListStateView(
          loading: !snapshot.hasData && !snapshot.hasError,
          error: snapshot.error,
          isEmpty: messages.isEmpty,
          onRefresh: _refreshMessages,
          skeletonItemHeight: 52,
          empty: _buildEmptyState(),
          child: ListView.builder(
            reverse: true,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              return _buildMessageBubble(
                message,
                message.senderId == _currentUserId,
              );
            },
          ),
        );
      },
    );
  }

  /// Shown until the first message: explains that the thread is private.
  Widget _buildEmptyState() {
    final loc = AppLocalizations.of(context);
    final thread = _thread;
    final other = thread == null
        ? ''
        : otherPartyName(loc, thread, _currentUserId);
    return StateView.empty(
      icon: Icons.lock_outline_rounded,
      title: loc.chatPrivateTitle,
      message: (thread?.isDriver(_currentUserId) ?? false)
          ? loc.chatPrivateDriver(other)
          : loc.chatPrivatePassenger(other),
    );
  }

  /// The other person in this thread.
  String? get _otherId {
    final thread = _thread;
    if (thread == null) return null;
    return _currentUserId == widget.passengerId
        ? thread.driverId
        : widget.passengerId;
  }

  PreferredSizeWidget _buildAppBar() {
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final thread = _thread;
    final name = thread == null
        ? ''
        : otherPartyName(loc, thread, _currentUserId);
    return AppBar(
      backgroundColor: AppColorsLight.primary,
      systemOverlayStyle: AppSystemBars.onHero,
      elevation: 0,
      centerTitle: false,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        // Report or block the other person; not once the driver
        // deleted their account.
        if (thread != null && !_closed && (_otherId ?? '').isNotEmpty)
          TrustMenu(
            userId: _otherId!,
            name: name,
            rideId: widget.rideId,
            color: Colors.white,
            onBlocked: () => Navigator.of(context).maybePop(),
          ),
      ],
      title: Row(
        children: [
          AppAvatar(
            name: name.isEmpty ? '?' : name,
            size: AppSpace.s40,
            onPrimary: true,
            imageUrl: thread?.otherAvatarUrl(_currentUserId),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  key: const Key('chat_title'),
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColorsLight.onPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (thread != null)
                  RouteLabel(
                    from: thread.departure,
                    to: thread.destination,
                    detail:
                        '${fmt.rideDate(thread.rideDate)} ${thread.rideTime}',
                    style: AppType.caption.copyWith(
                      fontWeight: FontWeight.w500,
                      color: AppColorsLight.accent,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Message message, bool isMe) {
    // A long press on the other person's message reports it.
    return GestureDetector(
      key: ValueKey('message_${message.id}'),
      onLongPress: isMe
          ? null
          : () => reportFlow(
              context,
              messageId: message.id,
              userId: message.senderId,
              rideId: widget.rideId,
            ),
      child: _bubble(message, isMe),
    );
  }

  Widget _bubble(Message message, bool isMe) {
    return Align(
      alignment: isMe
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isMe ? AppColorsLight.primary : Colors.white,
              // The flat corner points at the sender's side.
              borderRadius: BorderRadiusDirectional.only(
                topStart: const Radius.circular(20),
                topEnd: const Radius.circular(20),
                bottomStart: Radius.circular(isMe ? 20 : 0),
                bottomEnd: Radius.circular(isMe ? 0 : 20),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              message.content,
              textDirection: Formats.directionOf(message.content),
              style: AppType.body.copyWith(
                color: isMe
                    ? AppColorsLight.onPrimary
                    : AppColorsLight.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColorsLight.background,
                borderRadius: BorderRadius.circular(28),
              ),
              child: TextField(
                key: const Key('chat_input'),
                controller: _messageController,
                enabled: _thread != null && _loadError == null && !_closed,
                inputFormatters: [LengthLimitingTextInputFormatter(maxMessage)],
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                style: AppType.body,
                decoration: InputDecoration(
                  hintText: _closed
                      ? AppLocalizations.of(context).chatDriverDeleted
                      : AppLocalizations.of(context).chatInputHint,
                  hintStyle: AppType.body.copyWith(color: AppColorsLight.muted),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColorsLight.action,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              key: const Key('chat_send'),
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
              onPressed: _closed ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }
}
