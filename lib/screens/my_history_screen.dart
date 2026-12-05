import 'package:flutter/material.dart';

import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/booking.dart';
import '../models/ride.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../widgets/cancel_sheet.dart';
import '../widgets/phone_actions.dart';
import '../widgets/ride_list_item.dart';
import '../widgets/state_views.dart';
import 'my_rides_screen.dart' show SectionHeader;

/// The passenger side of My trips: each booking with its ride,
/// upcoming first, then past ones. A status timeline (requested →
/// accepted → done), or who cancelled and why; Contact the driver (and
/// Call / WhatsApp once accepted, if the driver gave a number); and,
/// while the ride hasn't left, Withdraw (a request) or Cancel (a booking)
/// with an optional reason.
class MyHistoryScreen extends StatefulWidget {
  const MyHistoryScreen({super.key});

  @override
  State<MyHistoryScreen> createState() => _MyHistoryScreenState();
}

class _MyHistoryScreenState extends State<MyHistoryScreen> {
  final _bookingService = BookingService();
  final _authService = AuthService();
  List<({Booking booking, Ride? ride})> _trips = [];
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = _authService.currentUser;
    if (user == null) return; // signed out: the app is returning to Login
    try {
      final trips = await _bookingService.getPassengerTrips(user.id);
      if (mounted) {
        setState(() {
          _trips = trips.where((t) => t.ride != null).toList();
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// A booking that can still change: pending or accepted on a ride that
  /// hasn't left.
  static bool isActive(Booking b, Ride ride, DateTime now) =>
      (b.status == 'pending' || b.status == 'accepted') &&
      ride.status == 'scheduled' &&
      ride.localDeparture.isAfter(now);

  Future<void> _cancel(Booking booking) async {
    if (await cancelBookingFlow(context, booking.id) && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return ListStateView(
      loading: _isLoading,
      error: _error,
      isEmpty: _trips.isEmpty,
      onRefresh: _load,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s12,
        AppSpace.screen,
        AppSpace.s24,
      ),
      skeletonItemHeight: RideCard.compactHeight,
      empty: StateView.empty(
        icon: Icons.history_rounded,
        title: loc.historyEmptyTitle,
        message: loc.historyEmptyBody,
      ),
      child: _buildList(),
    );
  }

  Widget _buildList() {
    final loc = AppLocalizations.of(context);
    final now = DateTime.now();
    final upcoming =
        _trips.where((t) => isActive(t.booking, t.ride!, now)).toList()..sort(
          (a, b) => a.ride!.localDeparture.compareTo(b.ride!.localDeparture),
        );
    final past =
        _trips.where((t) => !isActive(t.booking, t.ride!, now)).toList()..sort(
          (a, b) => b.ride!.localDeparture.compareTo(a.ride!.localDeparture),
        );
    final entries = <Object>[
      if (upcoming.isNotEmpty) ...[
        (loc.tripsUpcoming, 'history_section_upcoming'),
        ...upcoming,
      ],
      if (past.isNotEmpty) ...[
        (loc.tripsPast, 'history_section_past'),
        ...past,
      ],
    ];
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s4,
        AppSpace.screen,
        AppSpace.s24,
      ),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        if (entry is (String, String)) {
          return SectionHeader(label: entry.$1, key: Key(entry.$2));
        }
        final trip = entry as ({Booking booking, Ride? ride});
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
          child: _TripCard(
            key: ValueKey('booking_card_${trip.booking.id}'),
            booking: trip.booking,
            ride: trip.ride!,
            active: isActive(trip.booking, trip.ride!, now),
            onCancel: () => _cancel(trip.booking),
          ),
        );
      },
    );
  }
}

/// The ride's card with the booking under it: its state and actions.
class _TripCard extends StatelessWidget {
  const _TripCard({
    super.key,
    required this.booking,
    required this.ride,
    required this.active,
    required this.onCancel,
  });

  final Booking booking;
  final Ride ride;
  final bool active;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final status = booking.status;
    final reason = cancelReasonText(
      loc,
      booking.cancelReasonCode,
      booking.cancelReason,
    );
    // A cancelled ride cancels its bookings: say who did it.
    final byDriver = status == 'cancelled' && booking.cancelledBy == 'driver';
    return RideCardFor(
      ride: ride,
      onTap: () => AppNav.openRide(context, ride),
      extraTags: [
        if (booking.seats > 1)
          StatusBadge(
            label: loc.seatsLeft(booking.seats),
            tone: StatusTone.neutral,
            icon: Icons.event_seat_outlined,
          ),
      ],
      actions: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status == 'pending' ||
              status == 'accepted' ||
              status == 'completed')
            // A ride past its arrival reads "completed" before the job
            // marks it, as on the ride card.
            BookingTimeline(
              status: status == 'accepted' && ride.isDone
                  ? 'completed'
                  : status,
            )
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusBadge(
                key: const Key('history_status'),
                label: status == 'cancelled'
                    ? (byDriver ? loc.cancelledByDriver : loc.cancelledByYou)
                    : bookingStatusLabel(loc, status),
                tone: StatusTone.danger,
                icon: Icons.cancel_outlined,
              ),
            ),
          if (status == 'cancelled' && reason != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpace.s4),
              child: Text(
                loc.cancelReasonShown(reason),
                key: const Key('history_cancel_reason'),
                style: AppType.caption.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: AppSpace.s4),
          // The driver's number, once accepted on a ride not yet left.
          if (active && status == 'accepted' && !ride.driverDeleted)
            RidePhoneActions(
              key: const Key('history_phone'),
              rideId: ride.id,
              userId: ride.driverId,
            ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpace.s4,
            children: [
              // Nobody to write to once the driver deleted their account.
              if (!ride.driverDeleted)
                AppButton.text(
                  key: const Key('history_contact'),
                  label: loc.contactDriver,
                  icon: Icons.forum_outlined,
                  onPressed: () => AppNav.openChat(
                    context,
                    rideId: ride.id,
                    passengerId: booking.passengerId,
                  ),
                ),
              if (active)
                TextButton.icon(
                  key: const Key('history_cancel'),
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  onPressed: onCancel,
                  icon: const Icon(Icons.close, size: AppIconSize.sm),
                  label: Text(
                    status == 'pending'
                        ? loc.withdrawRequestAction
                        : loc.cancelBookingAction,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Requested → accepted → done, the reached steps filled; the current one
/// in bold. Readers hear the current step.
class BookingTimeline extends StatelessWidget {
  const BookingTimeline({super.key, required this.status});

  /// 'pending', 'accepted' or 'completed'.
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final reached = switch (status) {
      'completed' => 2,
      'accepted' => 1,
      _ => 0,
    };
    final steps = [
      status == 'pending' ? loc.statusPending : loc.timelineRequested,
      loc.timelineAccepted,
      loc.timelineDone,
    ];
    Color line(int i) => i <= reached ? c.action : c.border;
    return Semantics(
      key: const Key('history_timeline'),
      label: bookingStatusLabel(loc, status),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Each step takes a third: a dot on a line, its label under it.
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == 0 ? Colors.transparent : line(i),
                        ),
                      ),
                      Icon(
                        i < reached || (i == reached && status != 'pending')
                            ? Icons.check_circle
                            : i == reached
                            ? Icons.schedule
                            : Icons.radio_button_unchecked,
                        size: AppIconSize.sm,
                        color: i > reached
                            ? c.muted
                            : status == 'pending'
                            ? c.warning
                            : c.action,
                      ),
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == steps.length - 1
                              ? Colors.transparent
                              : line(i + 1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    steps[i],
                    textAlign: TextAlign.center,
                    style: AppType.caption.copyWith(
                      color: i <= reached ? c.onSurface : c.muted,
                      fontWeight: i == reached
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
