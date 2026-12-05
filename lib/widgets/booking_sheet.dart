import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../core/error_messages.dart';
import '../core/formatters.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import 'place_picker.dart';

/// Book: checks what can be checked on the phone (signed in, not one's
/// own ride, a free seat), then the booking sheet. True
/// when a request was sent; the confirmation is shown here.
Future<bool> bookRide(
  BuildContext context,
  Ride ride, {
  BookingService? service,
}) async {
  final loc = AppLocalizations.of(context);
  final user = AuthService().currentUser;
  if (user == null) {
    AppSnackbar.error(context, loc.signInToBook);
    return false;
  }
  if (ride.driverId == user.id) {
    AppSnackbar.error(context, loc.cannotBookOwnRide);
    return false;
  }
  if (ride.availableSeats <= 0) {
    AppSnackbar.error(context, loc.noSeatsLeftSorry);
    return false;
  }
  final sent = await showAppBottomSheet<bool>(
    context: context,
    title: loc.bookingSheetTitle,
    builder: (_) => BookingSheet(ride: ride, service: service),
  );
  if (sent != true || !context.mounted) return false;
  successHaptic();
  AppSnackbar.success(
    context,
    loc.bookingRequestSent(
      placeName(context, ride.originId, ride.departure),
      placeName(context, ride.destinationId, ride.destination),
    ),
  );
  return true;
}

/// Seats (1 to the free seats), the total, the meeting point and the
/// reminder that the money is shared in cash; Send asks the server
/// (request_booking, which checks the seats again under a lock).
class BookingSheet extends StatefulWidget {
  const BookingSheet({super.key, required this.ride, this.service});

  final Ride ride;
  final BookingService? service;

  @override
  State<BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<BookingSheet> {
  int _seats = 1;
  bool _sending = false;
  String? _error;

  int get _max => widget.ride.availableSeats.clamp(1, 8);

  Future<void> _send() async {
    final loc = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await (widget.service ?? BookingService()).requestBooking(
        widget.ride.id,
        seats: _seats,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = errorMessage(
          loc,
          e,
          overrides: {AppErrorKind.duplicate: loc.errorBookingDuplicate},
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final ride = widget.ride;
    final from = placeName(context, ride.originId, ride.departure);
    final to = placeName(context, ride.destinationId, ride.destination);
    final departure = ride.localDeparture;
    final unit = ride.seatPrice;
    final meeting = ride.meetingPoint?.trim();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The ride in one line: route, day and time.
          Text(
            '$from – $to',
            key: const Key('booking_route'),
            style: AppType.body.copyWith(
              color: c.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            '${fmt.pickedDay(departure)} · ${fmt.time(departure)}',
            style: AppType.body.copyWith(
              color: c.muted,
              fontFeatures: AppType.tabular,
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              Expanded(
                child: Text(
                  loc.bookingSeats,
                  style: AppType.label.copyWith(color: c.onSurface),
                ),
              ),
              IconButton.outlined(
                key: const Key('booking_seats_minus'),
                tooltip: loc.bookingSeatsFewer,
                onPressed: _seats > 1 && !_sending
                    ? () => setState(() => _seats--)
                    : null,
                icon: const Icon(Icons.remove, size: AppIconSize.sm),
              ),
              SizedBox(
                width: AppSpace.s48,
                child: Text(
                  '$_seats',
                  key: const Key('booking_seats'),
                  textAlign: TextAlign.center,
                  style: AppType.heading.copyWith(
                    color: c.onSurface,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ),
              IconButton.outlined(
                key: const Key('booking_seats_plus'),
                tooltip: loc.bookingSeatsMore,
                onPressed: _seats < _max && !_sending
                    ? () => setState(() => _seats++)
                    : null,
                icon: const Icon(Icons.add, size: AppIconSize.sm),
              ),
            ],
          ),
          if (unit != null) ...[
            const SizedBox(height: AppSpace.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    loc.bookingTotal,
                    style: AppType.label.copyWith(color: c.onSurface),
                  ),
                ),
                Text(
                  '$_seats × ${fmt.price(unit)}',
                  style: AppType.caption.copyWith(
                    color: c.muted,
                    fontFeatures: AppType.tabular,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Text(
                  fmt.price(unit * _seats),
                  key: const Key('booking_total'),
                  style: AppType.title.copyWith(
                    color: c.onSurface,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: AppSpace.s12),
          _InfoLine(
            icon: Icons.place_outlined,
            title: loc.detailsMeetingPoint,
            text: meeting == null || meeting.isEmpty
                ? loc.detailsMeetingUnknown
                : meeting,
          ),
          const SizedBox(height: AppSpace.s12),
          Container(
            key: const Key('booking_cash_reminder'),
            padding: const EdgeInsetsDirectional.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: c.primaryContainer,
              borderRadius: AppRadius.mdAll,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: AppIconSize.sm,
                  color: c.primary,
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    loc.bookingCashReminder,
                    style: AppType.caption.copyWith(color: c.onSurface),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            loc.bookingDriverDecides,
            style: AppType.caption.copyWith(color: c.muted),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.s12),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                key: const Key('booking_error'),
                style: AppType.body.copyWith(color: c.danger),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          AppButton.primary(
            key: const Key('booking_confirm'),
            label: loc.bookingSend,
            loading: _sending,
            onPressed: _sending ? null : _send,
          ),
        ],
      ),
    );
  }
}

/// An icon, a small title and a text.
class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: AppIconSize.sm, color: c.primary),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppType.caption.copyWith(color: c.muted)),
              Text(text, style: AppType.body.copyWith(color: c.onSurface)),
            ],
          ),
        ),
      ],
    );
  }
}
