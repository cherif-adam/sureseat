import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/app_error.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/chat_service.dart';
import '../services/ride_service.dart';
import '../widgets/cancel_sheet.dart';
import '../widgets/ride_list_item.dart';
import '../widgets/state_views.dart';

/// The driver side of My trips: the booking requests one tap away,
/// then the user's rides, upcoming first (soonest on top) and past ones
/// after (cancelled, departed, done; latest on top). An upcoming ride shows
/// its pending requests and can be cancelled with a reason; a tap opens it
/// with its passengers (accept, decline).
class MyRidesScreen extends StatefulWidget {
  const MyRidesScreen({super.key});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  final _rideService = RideService();
  final _bookingService = BookingService();
  final _authService = AuthService();
  final _chatService = ChatService();
  List<Ride> _rides = [];
  Map<String, int> _messageCounts = {};
  Map<String, int> _pending = {};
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
      final rides = await _rideService.getUserPublishedRides(user.id);
      final ids = rides.map((r) => r.id).toList();
      // Thread and request counts only decorate the cards: if they fail
      // (already logged), the cards show none.
      var counts = <String, int>{};
      var pending = <String, int>{};
      try {
        counts = await _chatService.threadCounts(ids);
      } on AppException {
        counts = {};
      }
      try {
        pending = await _bookingService.pendingCounts(ids);
      } on AppException {
        pending = {};
      }
      if (!mounted) return;
      setState(() {
        _rides = rides;
        _messageCounts = counts;
        _pending = pending;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  static bool isUpcoming(Ride r, DateTime now) =>
      r.status == 'scheduled' && r.localDeparture.isAfter(now);

  Future<void> _cancel(Ride ride) async {
    if (await cancelRideFlow(context, ride) && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.screen,
            AppSpace.s12,
            AppSpace.screen,
            0,
          ),
          child: AppCard(
            padding: EdgeInsetsDirectional.zero,
            child: AppListRow(
              key: const Key('trips_requests'),
              icon: Icons.inbox_outlined,
              title: loc.bookingRequestsTitle,
              subtitle: loc.requestsSubtitle,
              onTap: () => AppNav.openBookingRequests(context),
            ),
          ),
        ),
        Expanded(
          child: ListStateView(
            loading: _isLoading,
            error: _error,
            isEmpty: _rides.isEmpty,
            onRefresh: _load,
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.screen,
              AppSpace.s12,
              AppSpace.screen,
              AppSpace.s24,
            ),
            skeletonItemHeight: RideCard.compactHeight,
            empty: StateView.empty(
              icon: Icons.directions_car_outlined,
              title: loc.myRidesEmptyTitle,
              message: loc.myRidesEmptyBody,
              actionLabel: loc.offerRide,
              onAction: () => context.go(AppPaths.publish),
            ),
            child: _buildList(),
          ),
        ),
      ],
    );
  }

  Widget _buildList() {
    final loc = AppLocalizations.of(context);
    final now = DateTime.now();
    final upcoming = _rides.where((r) => isUpcoming(r, now)).toList()
      ..sort((a, b) => a.localDeparture.compareTo(b.localDeparture));
    final past = _rides.where((r) => !isUpcoming(r, now)).toList()
      ..sort((a, b) => b.localDeparture.compareTo(a.localDeparture));
    final entries = <Object>[
      if (upcoming.isNotEmpty) ...[
        (loc.tripsUpcoming, 'trips_section_upcoming'),
        ...upcoming,
      ],
      if (past.isNotEmpty) ...[(loc.tripsPast, 'trips_section_past'), ...past],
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
        final ride = entry as Ride;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
          child: RideListItem(
            key: ValueKey('ride_card_${ride.id}'),
            ride: ride,
            messageCount: _messageCounts[ride.id],
            pendingCount: isUpcoming(ride, now) ? _pending[ride.id] : null,
            onCancel: isUpcoming(ride, now) ? () => _cancel(ride) : null,
          ),
        );
      },
    );
  }
}

/// "UPCOMING", "PAST": a small heading over a part of a list.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      top: AppSpace.s12,
      bottom: AppSpace.s8,
    ),
    child: Semantics(
      header: true,
      child: Text(
        label.toUpperCase(),
        style: AppType.caption.copyWith(
          color: context.colors.muted,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
