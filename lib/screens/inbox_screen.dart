import 'package:flutter/material.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../widgets/conversation_list.dart';

/// The Messages tab: every private conversation of the signed-in user, as
/// a passenger and as a driver, most recent first.
class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return AnnotatedRegion(
      value: AppSystemBars.onCanvas,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpace.screen,
                  AppSpace.s16,
                  AppSpace.screen,
                  AppSpace.s4,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    loc.navMessages,
                    style: AppType.title.copyWith(color: c.onSurface),
                  ),
                ),
              ),
              Expanded(
                child: ConversationList(
                  load: (chat) => chat.myConversations(),
                  showRide: true,
                  emptyTitle: loc.inboxEmptyTitle,
                  emptyBody: loc.inboxEmptyBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
