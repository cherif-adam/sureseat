import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/booking.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../widgets/state_views.dart';

/// The driver's booking requests (My trips → Driver → Booking requests,
/// `/trips/requests`): accept, decline, or write to the passenger. Live.
class BookingRequestsScreen extends StatefulWidget {
  const BookingRequestsScreen({super.key});

  @override
  State<BookingRequestsScreen> createState() => _BookingRequestsScreenState();
}

class _BookingRequestsScreenState extends State<BookingRequestsScreen>
    with SingleTickerProviderStateMixin {
  final _bookingService = BookingService();
  final _authService = AuthService();

  late Stream<List<Booking>> _bookingsStream;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _bookingsStream = _subscribe().stream;
    _animationController.forward();
  }

  ({Stream<List<Booking>> stream, Future<void> firstEvent}) _subscribe() {
    final user = _authService.currentUser;
    return withFirstEvent(
      user == null
          ? const Stream<List<Booking>>.empty() // signed out: back to Login
          : _bookingService.getPendingBookingsForDriver(user.id),
    );
  }

  /// Pull-to-refresh and retry: subscribe again.
  Future<void> _refresh() {
    final next = _subscribe();
    setState(() => _bookingsStream = next.stream);
    return next.firstEvent.timeout(refreshTimeout, onTimeout: () {});
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleAccept(Booking booking) async {
    try {
      await _accept(booking);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    }
  }

  /// One server call: the seat is taken and the request accepted together,
  /// or neither (migration 0005). A full ride is refused with its own text.
  Future<void> _accept(Booking booking) async {
    try {
      await _bookingService.acceptBooking(booking.id);
    } on AppException catch (e) {
      if (e.kind != AppErrorKind.unavailable) rethrow;
      if (mounted) {
        AppSnackbar.error(context, AppLocalizations.of(context).noSeatsLeft);
      }
      return;
    }
    if (mounted) {
      successHaptic();
      AppSnackbar.success(
        context,
        AppLocalizations.of(context).bookingAccepted,
      );
    }
  }

  Future<void> _handleReject(Booking booking) async {
    try {
      await _bookingService.rejectBooking(booking.id);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
      return;
    }
    if (mounted) {
      AppSnackbar.show(context, AppLocalizations.of(context).bookingRejected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: AppColorsLight.background,
      body: Column(
        children: [
          _buildHeader(loc),
          Expanded(
            child: StreamBuilder<List<Booking>>(
              stream: _bookingsStream,
              builder: (context, snapshot) {
                final bookings = snapshot.data ?? [];
                return ListStateView(
                  loading: !snapshot.hasData && !snapshot.hasError,
                  error: snapshot.error,
                  isEmpty: bookings.isEmpty,
                  onRefresh: _refresh,
                  padding: const EdgeInsets.all(20),
                  skeletonItemHeight: 160,
                  empty: StateView.empty(
                    icon: Icons.notifications_none_rounded,
                    title: loc.requestsEmptyTitle,
                    message: loc.requestsEmptyBody,
                  ),
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    itemCount: bookings.length,
                    itemBuilder: (context, index) {
                      final booking = bookings[index];
                      return _buildBookingNotificationCard(booking, index);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(AppLocalizations loc) {
    return AnnotatedRegion(
      value: AppSystemBars.onHero,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColorsLight.heroGradient,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 20, 32),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: Colors.white,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.bookingRequestsTitle,
                        style: AppType.heading.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColorsLight.onPrimary,
                        ),
                      ),
                      Text(
                        loc.requestsSubtitle,
                        style: AppType.label.copyWith(
                          fontWeight: FontWeight.w400,
                          color: AppColorsLight.onPrimary.withValues(
                            alpha: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookingNotificationCard(Booking booking, int index) {
    final loc = AppLocalizations.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 400 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: AppColorsLight.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_add_rounded,
                    color: AppColorsLight.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.newRequest,
                        style: AppType.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColorsLight.onSurface,
                        ),
                      ),
                      Text(
                        loc.requestFrom(
                          booking.passengerName ?? loc.aPassenger,
                        ),
                        style: AppType.caption.copyWith(
                          color: AppColorsLight.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                // Private thread with this passenger about this ride.
                IconButton(
                  key: const Key('booking_write'),
                  tooltip: loc.writeAction,
                  icon: const Icon(
                    Icons.forum_outlined,
                    color: AppColorsLight.primary,
                  ),
                  onPressed: () => AppNav.openChat(
                    context,
                    rideId: booking.rideId,
                    passengerId: booking.passengerId,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              loc.requestBody,
              style: AppType.label.copyWith(
                fontWeight: FontWeight.w400,
                color: AppColorsLight.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton.secondary(
                    key: const Key('booking_refuse'),
                    label: loc.decline,
                    onPressed: () => _handleReject(booking),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton.primary(
                    key: const Key('booking_accept'),
                    label: loc.accept,
                    // The server would refuse a full ride: Decline only.
                    onPressed: booking.rideHasNoRoom
                        ? null
                        : () => _handleAccept(booking),
                  ),
                ),
              ],
            ),
            if (booking.rideHasNoRoom) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  key: const Key('booking_full_hint'),
                  seatsShortLabel(loc, booking.rideSeatsFree ?? 0),
                  style: AppType.caption.copyWith(color: AppColorsLight.muted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
