import 'package:flutter/material.dart';

import '../core/error_messages.dart';
import '../core/labels.dart';
import '../data/localities.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/booking.dart';
import '../models/ride.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/contact_service.dart';
import '../services/ride_service.dart';
import '../widgets/booking_sheet.dart';
import '../widgets/cancel_sheet.dart';
import '../widgets/phone_actions.dart';
import '../widgets/ride_list_item.dart';
import '../widgets/state_views.dart';
import '../widgets/trust_actions.dart';

/// A ride's details: route, day and time, price,
/// driver, seats, meeting point and the trip's conditions, with Contact
/// and Book at the bottom (Messages for one's own ride).
///
/// Shows [initial] (the card that was tapped) at once and reloads the ride
/// from the server, so the seats and the status are current. Only what the
/// ride says is shown: no rating, no arrival time, no map yet.
///
/// On the driver's own ride: its passengers, with Accept and
/// Decline on pending requests, Call / WhatsApp for accepted passengers who
/// gave a number, and Cancel ride (with a reason).
class RideDetailsScreen extends StatefulWidget {
  const RideDetailsScreen({
    super.key,
    required this.rideId,
    this.initial,
    this.rideService,
    this.bookingService,
  });

  final String rideId;
  final Ride? initial;
  final RideService? rideService;
  final BookingService? bookingService;

  @override
  State<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends State<RideDetailsScreen> {
  late final RideService _rides = widget.rideService ?? RideService();
  late final BookingService _bookings =
      widget.bookingService ?? BookingService();
  late Ride? _ride = widget.initial;

  /// The driver's view: every booking on the ride (null until loaded).
  List<Booking>? _passengers;

  /// The driver's view: accepted passengers' numbers, by passenger id.
  Map<String, String> _phones = const {};
  final Set<String> _busy = {};
  bool _loading = true;
  bool _gone = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ride = await _rides.getRide(widget.rideId);
      final me = AuthService().currentUser?.id;
      final passengers = ride != null && me != null && ride.driverId == me
          ? await _bookings.getRideBookings(ride.id)
          : null;
      final phones =
          passengers != null && passengers.any((b) => b.status == 'accepted')
          ? await _loadPhones(ride!.id)
          : const <String, String>{};
      if (!mounted) return;
      setState(() {
        _ride = ride ?? _ride;
        _gone = ride == null;
        _passengers = passengers;
        _phones = phones;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// No numbers rather than an error: the chat stays available.
  Future<Map<String, String>> _loadPhones(String rideId) async {
    try {
      return await ContactService().rideContacts(rideId);
    } catch (_) {
      return const {};
    }
  }

  Future<void> _book(Ride ride) async {
    if (await bookRide(context, ride) && mounted) await _load();
  }

  Future<void> _cancelRide(Ride ride) async {
    if (await cancelRideFlow(context, ride) && mounted) await _load();
  }

  /// Accept or decline one request; the server checks the seats under a
  /// lock and refuses a request that changed meanwhile.
  Future<void> _answer(Booking booking, {required bool accept}) async {
    final loc = AppLocalizations.of(context);
    setState(() => _busy.add(booking.id));
    try {
      if (accept) {
        await _bookings.acceptBooking(booking.id);
      } else {
        await _bookings.rejectBooking(booking.id);
      }
      if (!mounted) return;
      if (accept) successHaptic();
      AppSnackbar.success(
        context,
        accept ? loc.bookingAccepted : loc.bookingRejected,
      );
    } catch (e) {
      if (mounted) AppSnackbar.error(context, errorMessage(loc, e));
    } finally {
      if (mounted) setState(() => _busy.remove(booking.id));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final ride = _ride;
    return Scaffold(
      appBar: AppTopBar(
        title: loc.rideDetailsTitle,
        actions: [
          // Someone else's ride: report it, or block its driver.
          if (ride != null &&
              !ride.driverDeleted &&
              AuthService().currentUser?.id != ride.driverId)
            TrustMenu(
              userId: ride.driverId,
              name: ride.driverName,
              rideId: ride.id,
              onBlocked: () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
      body: ride == null
          ? (_loading
                ? const Center(child: CircularProgressIndicator())
                : _gone
                ? StateView.empty(
                    icon: Icons.event_busy_outlined,
                    title: loc.detailsGone,
                  )
                : StateView.error(error: _error!, onRetry: _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: _Body(
                ride: ride,
                gone: _gone,
                error: _error,
                onRetry: _load,
                passengers: _passengers,
                phones: _phones,
                busy: _busy,
                onAnswer: _answer,
              ),
            ),
      bottomNavigationBar: ride == null ? null : _actions(ride),
    );
  }

  Widget _actions(Ride ride) {
    final loc = AppLocalizations.of(context);
    final me = AuthService().currentUser?.id;
    final own = me != null && me == ride.driverId;
    final bookable =
        !_gone &&
        ride.status == 'scheduled' &&
        ride.availableSeats > 0 &&
        ride.localDeparture.isAfter(DateTime.now());
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.screen,
          AppSpace.s8,
          AppSpace.screen,
          AppSpace.s12,
        ),
        child: own
            ? Row(
                children: [
                  if (ride.status == 'scheduled' &&
                      ride.localDeparture.isAfter(DateTime.now())) ...[
                    Expanded(
                      child: AppButton.danger(
                        key: const Key('details_cancel_ride'),
                        label: loc.cancelRideAction,
                        onPressed: () => _cancelRide(ride),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                  ],
                  Expanded(
                    child: AppButton.secondary(
                      key: const Key('details_messages'),
                      label: loc.messages,
                      icon: Icons.forum_outlined,
                      onPressed: () => AppNav.openRideMessages(context, ride),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: AppButton.secondary(
                      key: const Key('details_contact'),
                      label: loc.contactAction,
                      // Nobody to write to once the driver deleted
                      // their account.
                      onPressed: me == null || ride.driverDeleted
                          ? null
                          : () => AppNav.openChat(
                              context,
                              rideId: ride.id,
                              passengerId: me,
                            ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: AppButton.primary(
                      key: const Key('details_book'),
                      label: loc.bookAction,
                      onPressed: bookable ? () => _book(ride) : null,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.ride,
    required this.gone,
    required this.error,
    required this.onRetry,
    this.passengers,
    this.phones = const {},
    this.busy = const {},
    this.onAnswer,
  });

  final Ride ride;
  final bool gone;
  final Object? error;
  final Future<void> Function() onRetry;
  final List<Booking>? passengers;
  final Map<String, String> phones;
  final Set<String> busy;
  final Future<void> Function(Booking, {required bool accept})? onAnswer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final me = AuthService().currentUser?.id;
    final notice = gone
        ? loc.detailsGone
        : ride.isCancelled
        ? loc.detailsCancelled
        : ride.isDone
        ? loc.rideStateDone
        : !ride.localDeparture.isAfter(DateTime.now())
        ? loc.detailsDeparted
        : me == ride.driverId
        ? loc.detailsOwnRide
        : null;
    final total = ride.seatsTotal;
    // The estimated road distance, as Publish shows it for the price.
    final km = Localities.instance?.roadKm(ride.originId, ride.destinationId);
    final meeting = ride.meetingPoint?.trim();
    final reason = cancelReasonText(
      loc,
      ride.cancelReasonCode,
      ride.cancelReason,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s16,
        AppSpace.screen,
        AppSpace.s24,
      ),
      children: [
        if (error != null) ...[
          ErrorBanner(error: error!, onRetry: onRetry),
          const SizedBox(height: AppSpace.s12),
        ],
        if (notice != null) ...[
          StatusBadge(
            key: const Key('details_notice'),
            label: notice,
            tone: gone || ride.isCancelled
                ? StatusTone.danger
                : StatusTone.info,
          ),
          if (ride.isCancelled && reason != null) ...[
            const SizedBox(height: AppSpace.s4),
            Text(reason, style: AppType.body.copyWith(color: c.muted)),
          ],
          const SizedBox(height: AppSpace.s12),
        ],
        RideCardFor(key: const Key('details_card'), ride: ride, detailed: true),
        const SizedBox(height: AppSpace.s16),
        if (passengers != null)
          _Section(
            icon: Icons.groups_outlined,
            title: loc.passengersTitle,
            child: passengers!.isEmpty
                ? Text(
                    loc.passengersEmpty,
                    key: const Key('details_passengers_empty'),
                    style: AppType.body.copyWith(color: c.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final b in passengers!)
                        _PassengerRow(
                          key: ValueKey('passenger_${b.id}'),
                          booking: b,
                          ride: ride,
                          phone: phones[b.passengerId],
                          onBlocked: onRetry,
                          busy: busy.contains(b.id),
                          onAnswer: onAnswer,
                        ),
                    ],
                  ),
          ),
        _Section(
          icon: Icons.event_seat_outlined,
          title: loc.bookingSeats,
          child: Text(
            total == null
                ? loc.seatsLeft(ride.availableSeats)
                : ride.availableSeats <= 0
                ? loc.detailsFull(total)
                : loc.detailsSeats(ride.availableSeats, total),
            key: const Key('details_seats'),
            style: AppType.body.copyWith(
              color: c.onSurface,
              fontFeatures: AppType.tabular,
            ),
          ),
        ),
        if (km != null && km >= 1)
          _Section(
            icon: Icons.straighten,
            title: '',
            child: Text(
              loc.distanceAbout(km.round().toString()),
              style: AppType.body.copyWith(color: c.muted),
            ),
          ),
        _Section(
          icon: Icons.place_outlined,
          title: loc.detailsMeetingPoint,
          child: Text(
            meeting == null || meeting.isEmpty
                ? loc.detailsMeetingUnknown
                : meeting,
            key: const Key('details_meeting'),
            style: AppType.body.copyWith(
              color: meeting == null || meeting.isEmpty ? c.muted : c.onSurface,
            ),
          ),
        ),
        _Section(
          icon: Icons.tune,
          title: loc.detailsConditions,
          child: ride.hasPreferences
              ? Wrap(
                  key: const Key('details_conditions'),
                  spacing: AppSpace.s8,
                  runSpacing: AppSpace.s8,
                  children: [
                    for (final (icon, label) in _conditions(loc, ride))
                      AppChip(label: label, icon: icon),
                  ],
                )
              : Text(
                  loc.detailsNoConditions,
                  style: AppType.body.copyWith(color: c.muted),
                ),
        ),
        _Section(
          icon: Icons.person_outline,
          title: loc.roleDriver,
          child: Row(
            children: [
              AppAvatar(
                name: driverLabel(loc, ride),
                size: AppSpace.s40,
                imageUrl: ride.driverAvatarUrl,
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Text(
                  driverLabel(loc, ride),
                  style: AppType.label.copyWith(color: c.onSurface),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static List<(IconData, String)> _conditions(AppLocalizations loc, Ride ride) {
    return [
      if (ride.hasAc != null)
        (
          ride.hasAc! ? Icons.ac_unit : Icons.air,
          ride.hasAc! ? loc.prefAc : loc.prefNoAc,
        ),
      if (ride.luggage != null)
        (
          Icons.luggage_outlined,
          switch (ride.luggage) {
            'large' => loc.prefLuggageLarge,
            'medium' => loc.prefLuggageMedium,
            _ => loc.prefLuggageSmall,
          },
        ),
      if (ride.smokingAllowed != null)
        (
          ride.smokingAllowed! ? Icons.smoking_rooms : Icons.smoke_free,
          ride.smokingAllowed! ? loc.prefSmoking : loc.prefNoSmoking,
        ),
      if (ride.petsAllowed != null)
        (Icons.pets, ride.petsAllowed! ? loc.prefPets : loc.prefNoPets),
      if (ride.maxTwoBack ?? false)
        (Icons.airline_seat_recline_normal, loc.prefMaxTwoBack),
    ];
  }
}

/// A passenger of the driver's ride: name, seats, status (who cancelled
/// and why), Accept and Decline while pending, Write once accepted, and
/// Call / WhatsApp when the accepted passenger gave a number.
class _PassengerRow extends StatelessWidget {
  const _PassengerRow({
    super.key,
    required this.booking,
    required this.ride,
    required this.busy,
    required this.onAnswer,
    this.phone,
    this.onBlocked,
  });

  final Booking booking;
  final Ride ride;
  final String? phone;

  /// After the driver blocks this passenger (reload the list).
  final VoidCallback? onBlocked;
  final bool busy;
  final Future<void> Function(Booking, {required bool accept})? onAnswer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final name = booking.passengerName?.trim();
    final shown = name == null || name.isEmpty ? loc.aPassenger : name;
    final status = booking.status;
    final reason = cancelReasonText(
      loc,
      booking.cancelReasonCode,
      booking.cancelReason,
    );
    final tone = switch (status) {
      'accepted' || 'completed' => StatusTone.success,
      'pending' => StatusTone.warning,
      _ => StatusTone.danger,
    };
    final label = status == 'cancelled'
        ? (booking.cancelledBy == 'driver'
              ? loc.cancelledByYou
              : loc.cancelledByPassenger)
        : bookingStatusLabel(loc, status);
    final open =
        ride.status == 'scheduled' &&
        ride.localDeparture.isAfter(DateTime.now());
    final noRoom = ride.availableSeats < booking.seats;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(name: shown, size: AppSpace.s32),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shown,
                      style: AppType.label.copyWith(color: c.onSurface),
                    ),
                    Text(
                      loc.seatsLeft(booking.seats),
                      style: AppType.caption.copyWith(color: c.muted),
                    ),
                    // Under the name, so the ⋮ menu fits at 320 dp.
                    const SizedBox(height: AppSpace.s4),
                    StatusBadge(label: label, tone: tone),
                  ],
                ),
              ),
              TrustMenu(
                userId: booking.passengerId,
                name: shown,
                rideId: ride.id,
                onBlocked: onBlocked,
              ),
            ],
          ),
          if (status == 'cancelled' && reason != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpace.s40,
                top: AppSpace.s4,
              ),
              child: Text(
                loc.cancelReasonShown(reason),
                style: AppType.caption.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          if (open && (status == 'pending' || status == 'accepted'))
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpace.s4,
              children: [
                AppButton.text(
                  key: const Key('passenger_write'),
                  label: loc.contactAction,
                  icon: Icons.chat_bubble_outline,
                  onPressed: () => AppNav.openChat(
                    context,
                    rideId: ride.id,
                    passengerId: booking.passengerId,
                  ),
                ),
                if (status == 'pending') ...[
                  AppButton.text(
                    key: const Key('passenger_reject'),
                    label: loc.decline,
                    onPressed: busy || onAnswer == null
                        ? null
                        : () => onAnswer!(booking, accept: false),
                  ),
                  AppButton.secondary(
                    key: const Key('passenger_accept'),
                    label: loc.accept,
                    expand: false,
                    loading: busy,
                    onPressed: busy || onAnswer == null || noRoom
                        ? null
                        : () => onAnswer!(booking, accept: true),
                  ),
                ],
              ],
            ),
          if (open && status == 'accepted' && phone != null)
            PhoneActions(key: const Key('passenger_phone'), phone: phone!),
          // The server would refuse: say why Accept is off (Decline stays).
          if (open && status == 'pending' && noRoom)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                key: const Key('passenger_full_hint'),
                seatsShortLabel(loc, ride.availableSeats),
                style: AppType.caption.copyWith(color: c.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// A titled block of the page: an icon, a small title and its content.
class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 2),
            child: Icon(icon, size: AppIconSize.md, color: c.primary),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title.isNotEmpty)
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: AppType.caption.copyWith(
                        color: c.muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (title.isNotEmpty) const SizedBox(height: AppSpace.s4),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
