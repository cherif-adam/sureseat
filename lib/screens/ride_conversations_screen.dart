import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../widgets/conversation_list.dart';
import '../widgets/route_label.dart';

/// A driver's private conversations about one of their rides: one row per
/// person who wrote (or was written to), most recent first.
class RideConversationsScreen extends StatelessWidget {
  const RideConversationsScreen({super.key, required this.rideId, this.ride});

  final String rideId;

  /// The ride, for its route in the title, when the caller has it.
  final Ride? ride;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final ride = this.ride;
    return Scaffold(
      backgroundColor: AppColorsLight.background,
      appBar: AppBar(
        backgroundColor: AppColorsLight.primary,
        systemOverlayStyle: AppSystemBars.onHero,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              loc.messages,
              style: AppType.heading.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColorsLight.onPrimary,
              ),
            ),
            if (ride != null)
              RouteLabel(
                from: ride.departure,
                to: ride.destination,
                detail: '${fmt.rideDate(ride.rideDate)} ${ride.time}',
                style: AppType.caption.copyWith(
                  color: AppColorsLight.onPrimary.withValues(alpha: 0.7),
                ),
              ),
          ],
        ),
      ),
      body: ConversationList(
        load: (chat) => chat.myConversations(rideId: rideId),
        showRide: false,
        emptyTitle: loc.rideMessagesEmptyTitle,
        emptyBody: loc.rideMessagesEmptyBody,
      ),
    );
  }
}
