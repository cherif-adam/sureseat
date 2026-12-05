import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import 'place_picker.dart';

/// A [Ride] as a compact [RideCard] in a list, with a secondary row of
/// actions:
/// - someone else's ride: Contact (a private thread with the driver) and
///   Book (the booking sheet; disabled when the ride is full);
/// - the user's own ride: Messages (its private threads, with their count)
///   and, in My trips, its pending requests and Cancel (with a reason;
///   nothing is deleted).
/// Tapping the card opens the ride's details page.
class RideListItem extends StatelessWidget {
  const RideListItem({
    super.key,
    required this.ride,
    this.onBook,
    this.onCancel,
    this.messageCount,
    this.pendingCount,
  });

  final Ride ride;
  final VoidCallback? onBook;

  /// The driver's Cancel, for an upcoming ride in My trips.
  final VoidCallback? onCancel;

  /// Pending requests on the driver's ride, as a badge.
  final int? pendingCount;

  /// The number of private threads, on the driver's Messages button.
  final int? messageCount;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final c = context.colors;
    final own = AuthService().currentUser?.id == ride.driverId;
    final count = messageCount ?? 0;
    final pending = pendingCount ?? 0;
    return RideCardFor(
      ride: ride,
      extraTags: [
        if (own && pending > 0)
          StatusBadge(
            key: const Key('ride_pending_count'),
            label: loc.pendingCount(pending),
            tone: StatusTone.warning,
            icon: Icons.inbox_outlined,
          ),
      ],
      onTap: () => AppNav.openRide(context, ride),
      actions: Wrap(
        alignment: WrapAlignment.end,
        spacing: AppSpace.s4,
        children: [
          if (own)
            TextButton.icon(
              key: const Key('ride_messages'),
              onPressed: () => AppNav.openRideMessages(context, ride),
              icon: Badge(
                isLabelVisible: count > 0,
                backgroundColor: c.action,
                label: Text(
                  '$count',
                  key: const Key('ride_messages_count'),
                  style: AppType.caption.copyWith(
                    color: c.onAction,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppType.tabular,
                    height: 1,
                  ),
                ),
                child: const Icon(Icons.forum_outlined, size: AppIconSize.sm),
              ),
              label: Text(loc.messages),
            )
          else
            AppButton.text(
              key: const Key('ride_contact'),
              label: loc.contactAction,
              icon: Icons.chat_bubble_outline,
              onPressed: () => _contact(context),
            ),
          if (onCancel != null)
            TextButton.icon(
              key: const Key('my_ride_cancel'),
              style: TextButton.styleFrom(foregroundColor: c.danger),
              onPressed: onCancel,
              icon: const Icon(Icons.event_busy_outlined, size: AppIconSize.sm),
              label: Text(loc.cancelRideAction),
            ),
          // Secondary in a list: the screen's one teal action is Search;
          // the details page has the primary Book.
          if (!own && onBook != null)
            AppButton.secondary(
              key: const Key('ride_book'),
              label: loc.bookAction,
              expand: false,
              onPressed: ride.availableSeats > 0 ? onBook : null,
            ),
        ],
      ),
    );
  }

  void _contact(BuildContext context) {
    final me = AuthService().currentUser?.id;
    if (me == null) return;
    AppNav.openChat(context, rideId: ride.id, passengerId: me);
  }
}

/// [ride]'s data in a [RideCard]: names in the user's language, the
/// departure in the phone's time, the price per seat.
class RideCardFor extends StatelessWidget {
  const RideCardFor({
    super.key,
    required this.ride,
    this.detailed = false,
    this.actions,
    this.onTap,
    this.extraTags = const [],
  });

  final Ride ride;
  final bool detailed;

  /// Badges after the ride's own (its state, daily).
  final List<Widget> extraTags;
  final Widget? actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final unit = ride.seatPrice;
    final price = unit == null ? fmt.storedPrice(ride.price) : fmt.price(unit);
    final seats = loc.seatsLeft(ride.availableSeats);
    final time = fmt.time(ride.localDeparture);
    final from = placeName(context, ride.originId, ride.departure);
    final to = placeName(context, ride.destinationId, ride.destination);
    return RideCard(
      variant: detailed ? RideCardVariant.detailed : RideCardVariant.compact,
      departureTime: time,
      from: from,
      to: to,
      price: price,
      priceCaption: loc.pricePerSeat,
      driverName: driverLabel(loc, ride),
      driverAvatarUrl: ride.driverAvatarUrl,
      seatsLabel: seats,
      seatsFull: ride.availableSeats <= 0,
      dateLabel: fmt.pickedDay(ride.localDeparture),
      description: ride.description,
      tags: [
        ?_stateBadge(loc, ride),
        if (ride.isDaily)
          StatusBadge(
            label: loc.dailyBadge,
            tone: StatusTone.info,
            icon: Icons.repeat,
          ),
        ...extraTags,
      ],
      semanticLabel: loc.rideSummary(
        time,
        from,
        to,
        price,
        RideCard.firstName(driverLabel(loc, ride)),
        seats,
      ),
      actions: actions,
      onTap: onTap,
    );
  }
}

/// Cancelled, completed or on the road: what a ride that can't be booked
/// any more became (null while it is upcoming). "Completed" reads the same
/// for drivers and passengers.
StatusBadge? _stateBadge(AppLocalizations loc, Ride ride) {
  if (ride.isCancelled) {
    return StatusBadge(
      key: const Key('ride_state_cancelled'),
      label: loc.rideStateCancelled,
      tone: StatusTone.danger,
      icon: Icons.event_busy_outlined,
    );
  }
  if (ride.isDone) {
    return StatusBadge(
      key: const Key('ride_state_done'),
      label: loc.rideStateDone,
      tone: StatusTone.success,
      icon: Icons.check_circle_outline,
    );
  }
  if (!ride.localDeparture.isAfter(DateTime.now())) {
    return StatusBadge(
      key: const Key('ride_state_departed'),
      label: loc.rideStateDeparted,
      tone: StatusTone.neutral,
      icon: Icons.directions_car_outlined,
    );
  }
  return null;
}
