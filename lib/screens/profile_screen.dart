import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_error.dart';
import '../core/demo.dart';
import '../core/directional_icons.dart';
import '../core/error_messages.dart';
import '../core/formatters.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/app_user.dart';
import '../navigation/app_nav.dart';
import '../providers/auth_controller.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/ride_service.dart';
import 'settings_screen.dart';

/// The Profile tab: a hero with the initials,
/// the name and "member since"; an Activity card with real counts (or none
/// if they can't be loaded); Account (personal info, Settings);
/// sign-out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

typedef _Stats = ({int rides, int bookings});

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _rideService = RideService();
  final _bookingService = BookingService();

  AppUser? _profile;
  bool _profileLoading = true;
  _Stats? _stats;
  bool _statsLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = _authService.currentUser;
    if (user == null) return; // signed out: the app is returning to Login
    await Future.wait([_loadProfile(user.id), _loadStats(user.id)]);
  }

  Future<void> _loadProfile(String userId) async {
    try {
      final profile = await _authService.getUserProfile(userId);
      if (mounted) setState(() => _profile = profile);
    } catch (e) {
      // The page stays usable (edit, sign out); the error says what failed.
      if (mounted) {
        final loc = AppLocalizations.of(context);
        AppSnackbar.show(
          context,
          errorMessage(loc, e),
          tone: StatusTone.danger,
          actionLabel: loc.stateRetry,
          onAction: _load,
        );
      }
    } finally {
      if (mounted) setState(() => _profileLoading = false);
    }
  }

  Future<void> _loadStats(String userId) async {
    if (mounted) setState(() => _statsLoading = true);
    _Stats? stats;
    try {
      final counts = await Future.wait([
        _rideService.countPublishedRides(userId),
        _bookingService.countBookings(userId),
      ]);
      stats = (rides: counts[0], bookings: counts[1]);
    } on AppException {
      stats = null; // no numbers rather than wrong ones
    }
    if (mounted) {
      setState(() {
        _stats = stats;
        _statsLoading = false;
      });
    }
  }

  Future<void> _edit() async {
    final updated = await AppNav.openEditProfile(
      context,
      _profile?.fullName ?? '',
    );
    if (updated ?? false) unawaited(_load());
  }

  Future<void> _logout() async {
    final loc = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: loc.signOut,
      message: loc.signOutConfirm,
      confirmLabel: loc.signOutAction,
      cancelLabel: loc.cancel,
      destructive: true,
      icon: DirectionalIcons.logout,
      confirmKey: const Key('sign_out_confirm'),
    );
    if (!confirmed || !mounted) return;
    // The router returns to Login when the session ends.
    await context.read<AuthController>().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final email = _authService.currentUser?.email ?? '';
    final isDemo = Demo.isDemoEmail(email);
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _buildHeader(),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpace.screen,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSectionLabel(loc.sectionAccount),
                  AppCard(
                    padding: EdgeInsetsDirectional.zero,
                    child: Column(
                      children: [
                        AppListRow(
                          key: const Key('profile_edit'),
                          icon: Icons.person_outline,
                          title: loc.personalInfo,
                          subtitle: isDemo ? loc.demoAccountSubtitle : email,
                          onTap: _edit,
                        ),
                        const SettingsDivider(),
                        AppListRow(
                          key: const Key('profile_settings'),
                          icon: Icons.settings_outlined,
                          title: loc.settingsTitle,
                          subtitle: loc.settingsSubtitle,
                          onTap: () => AppNav.openSettings(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.s24),
                  AppCard(
                    padding: EdgeInsetsDirectional.zero,
                    child: AppListRow(
                      key: const Key('profile_sign_out'),
                      icon: DirectionalIcons.logout,
                      title: loc.signOut,
                      destructive: true,
                      onTap: _logout,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final profile = _profile;
    final name =
        profile?.fullName ??
        (_profileLoading ? null : _authService.currentUser?.email);
    final since = profile?.createdAt;
    final showActivity = _statsLoading || _stats != null;
    const overlap = AppSpace.s40;
    final hero = HeroHeader(
      motif: MotifPlacement.corner,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpace.hero,
        AppSpace.s16,
        AppSpace.hero,
        AppSpace.s24 + (showActivity ? overlap : 0),
      ),
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              header: true,
              child: Text(
                loc.navProfile,
                style: AppType.heading.copyWith(color: c.onHero),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          AppAvatar(
            name: name ?? '',
            size: AppSpace.s80,
            onPrimary: true,
            imageUrl: profile?.avatarUrl,
          ),
          const SizedBox(height: AppSpace.s12),
          if (name == null)
            Container(
              width: AppSpace.s80 * 2,
              height: AppSpace.s24,
              decoration: BoxDecoration(
                color: c.heroControl,
                borderRadius: AppRadius.fullAll,
              ),
            )
          else
            Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.title.copyWith(color: c.onHero),
            ),
          if (since != null) ...[
            const SizedBox(height: AppSpace.s4),
            Text(
              loc.memberSince(Formats.of(context).monthYear(since)),
              textAlign: TextAlign.center,
              style: AppType.body.copyWith(color: c.onHeroMuted),
            ),
          ],
        ],
      ),
    );
    if (!showActivity) return hero;
    return OverlapColumn(
      overlap: overlap,
      base: hero,
      overlay: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.screen,
        ),
        child: _ActivityCard(stats: _stats),
      ),
    );
  }
}

/// The Activity section: rides published and booking requests made, each
/// opening that side of My trips. Bars while the counts load.
class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.stats});

  final _Stats? stats;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final c = context.colors;
    return FloatingCard(
      padding: const EdgeInsetsDirectional.all(AppSpace.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.s12,
              AppSpace.s8,
              AppSpace.s12,
              0,
            ),
            child: Semantics(
              header: true,
              child: Text(
                loc.sectionActivity.toUpperCase(),
                style: AppType.caption.copyWith(
                  color: c.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Stat(
                    key: const Key('profile_stat_rides'),
                    value: stats?.rides,
                    label: loc.statRides(stats?.rides ?? 2),
                    onTap: () => AppNav.showTrips(context, driver: true),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpace.s12,
                  ),
                  child: VerticalDivider(
                    width: AppSpace.s8,
                    thickness: 1,
                    color: c.divider,
                  ),
                ),
                Expanded(
                  child: _Stat(
                    key: const Key('profile_stat_bookings'),
                    value: stats?.bookings,
                    label: loc.statBookings(stats?.bookings ?? 2),
                    onTap: () => AppNav.showTrips(context, driver: false),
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

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.value,
    required this.label,
    required this.onTap,
  });

  /// Null while loading.
  final int? value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final value = this.value;
    return Semantics(
      button: true,
      label: value == null ? label : '$value $label',
      excludeSemantics: true,
      child: InkWell(
        onTap: value == null ? null : onTap,
        borderRadius: AppRadius.mdAll,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpace.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (value == null)
                Container(
                  width: AppSpace.s32,
                  height: AppSpace.s24,
                  margin: const EdgeInsetsDirectional.only(bottom: AppSpace.s4),
                  decoration: BoxDecoration(
                    color: c.skeleton,
                    borderRadius: AppRadius.smAll,
                  ),
                )
              else
                Text(
                  '$value',
                  style: AppType.title.copyWith(
                    color: c.onSurface,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              Text(label, style: AppType.caption.copyWith(color: c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}
