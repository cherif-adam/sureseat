import 'package:flutter/material.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';
import 'my_history_screen.dart';
import 'my_rides_screen.dart';

/// The My trips tab: a "Passenger / Driver" switch over the passenger's
/// bookings (History) and the driver's rides (Published rides, with the
/// booking requests one tap away). Both lists stay alive, so each keeps its
/// scroll position.
class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key, this.driver = false, this.onRoleChanged});

  /// Shows the driver side first (`/trips?role=driver`).
  final bool driver;

  /// Called when the user switches side; the router keeps it in the URL.
  final ValueChanged<bool>? onRoleChanged;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsScreenState extends State<TripsScreen> {
  late bool _driver = widget.driver;

  @override
  void didUpdateWidget(TripsScreen old) {
    super.didUpdateWidget(old);
    if (widget.driver != old.driver) _driver = widget.driver;
  }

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
                  AppSpace.s12,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    loc.tripsTitle,
                    style: AppType.title.copyWith(color: c.onSurface),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.screen,
                ),
                child: SegmentedControl<bool>(
                  segments: [
                    Segment(
                      value: false,
                      label: loc.rolePassenger,
                      key: const Key('trips_passenger'),
                    ),
                    Segment(
                      value: true,
                      label: loc.roleDriver,
                      key: const Key('trips_driver'),
                    ),
                  ],
                  selected: _driver,
                  onChanged: (driver) {
                    setState(() => _driver = driver);
                    widget.onRoleChanged?.call(driver);
                  },
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              Expanded(
                child: IndexedStack(
                  index: _driver ? 1 : 0,
                  children: [
                    TickerMode(
                      enabled: !_driver,
                      child: const MyHistoryScreen(),
                    ),
                    TickerMode(enabled: _driver, child: const MyRidesScreen()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
