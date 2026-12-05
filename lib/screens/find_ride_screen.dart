import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_error.dart';
import '../core/formatters.dart';
import '../data/localities.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../models/ride_query.dart';
import '../services/auth_service.dart';
import '../services/ride_service.dart';
import '../services/trust_service.dart';
import '../widgets/booking_sheet.dart';
import '../widgets/place_picker.dart';
import '../widgets/ride_list_item.dart';
import '../widgets/state_views.dart';

/// The Search tab, the app's home: a navy hero
/// with a greeting, a floating search card (from, to, date, Search), recent
/// and popular routes, and the rides below on the canvas, grouped by day.
///
/// The server does the search: towns or whole governorates, a day
/// and part of the day, A/C and luggage; past, full and cancelled rides
/// never come back. Results arrive 20 at a time as the list scrolls.
class FindRideScreen extends StatefulWidget {
  const FindRideScreen({super.key, this.rideService});

  final RideService? rideService;

  @override
  State<FindRideScreen> createState() => _FindRideScreenState();
}

/// A route the user can tap to search it.
typedef _Route = ({String from, bool fromGov, String to, bool toGov});

class _FindRideScreenState extends State<FindRideScreen> {
  late final RideService _rideService = widget.rideService ?? RideService();
  final _authService = AuthService();
  final _scroll = ScrollController();

  // The search card (what the button will search), and what the results
  // show.
  PlacePick _from = const PlacePick.any();
  PlacePick _to = const PlacePick.any();
  DateTime? _date;
  RideQuery _applied = const RideQuery();

  bool _isLoading = true;
  Object? _error;
  List<Ride> _rides = [];
  RideCursor? _next;
  bool _loadingMore = false;
  Object? _moreError;

  /// Each search gets a number; a page that arrives for an older search
  /// is dropped.
  int _generation = 0;

  String? _firstName;
  List<_Route> _recent = [];

  /// List items animate in only just after a load, not when scrolled to.
  DateTime _loadedAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const _entranceWindow = Duration(milliseconds: 800);

  static const _recentKey = 'recent_searches';

  // l10n-ignore-start: locality ids (assets/data/tn_localities.json)
  /// Busy intercity routes (louage lines), searched in one tap.
  static const List<_Route> _popular = [
    (
      from: 'tn-tunis-tunis',
      fromGov: false,
      to: 'tn-sousse-sousse',
      toGov: false,
    ),
    (from: 'tn-tunis-tunis', fromGov: false, to: 'tn-sfax-sfax', toGov: false),
    (
      from: 'tn-sousse-sousse',
      fromGov: false,
      to: 'tn-tunis-tunis',
      toGov: false,
    ),
    (
      from: 'tn-tunis-tunis',
      fromGov: false,
      to: 'tn-nabeul-nabeul',
      toGov: false,
    ),
    (
      from: 'tn-tunis-tunis',
      fromGov: false,
      to: 'tn-bizerte-bizerte',
      toGov: false,
    ),
    (from: 'tn-sfax-sfax', fromGov: false, to: 'tn-tunis-tunis', toGov: false),
    (
      from: 'tn-tunis-tunis',
      fromGov: false,
      to: 'tn-monastir-monastir',
      toGov: false,
    ),
    (
      from: 'tn-tunis-tunis',
      fromGov: false,
      to: 'tn-medenine-djerba-houmt-souk',
      toGov: false,
    ),
  ];
  // l10n-ignore-end

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadRides();
    _loadName();
    _loadRecent();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadName() async {
    final user = _authService.currentUser;
    if (user == null) return;
    try {
      final profile = await _authService.getUserProfile(user.id);
      if (mounted) {
        setState(() => _firstName = RideCard.firstName(profile.fullName));
      }
    } on AppException {
      // Already logged; the greeting goes without the name.
    }
  }

  // ── Recent searches (on the phone only) ─────────────────────────────────

  static String _encode(_Route r) =>
      '${r.from}|${r.fromGov ? 1 : 0}|${r.to}|${r.toGov ? 1 : 0}';

  static _Route? _decode(String s) {
    final p = s.split('|');
    if (p.length != 4) return null;
    return (from: p[0], fromGov: p[1] == '1', to: p[2], toGov: p[3] == '1');
  }

  Future<void> _loadRecent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_recentKey) ?? const [];
      if (mounted) {
        setState(
          () => _recent = list.map(_decode).whereType<_Route>().toList(),
        );
      }
    } catch (_) {
      // No recent searches is fine.
    }
  }

  Future<void> _remember(_Route route) async {
    final list = [
      route,
      ..._recent.where((r) => _encode(r) != _encode(route)),
    ].take(4).toList();
    setState(() => _recent = list);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_recentKey, list.map(_encode).toList());
    } catch (_) {
      // Kept for this session only.
    }
  }

  // ── Loading ─────────────────────────────────────────────────────────────

  /// The first page for [_applied].
  /// The drivers the user blocked, refreshed with each new search.
  Set<String> _blocked = const {};

  Future<void> _loadRides() async {
    final generation = ++_generation;
    try {
      try {
        _blocked = await TrustService().blockedIds();
      } catch (_) {
        // Search still works; the server refuses a booking on their rides.
      }
      final page = await _rideService.searchRides(
        _applied,
        hideDrivers: _blocked,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _rides = page.rides;
        _next = page.next;
        _moreError = null;
        _error = null;
        _loadedAt = DateTime.now();
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() => _error = e);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onScroll() {
    final position = _scroll.position;
    if (position.extentAfter < 800) _loadMore();
  }

  Future<void> _loadMore() async {
    final next = _next;
    if (next == null || _loadingMore || _moreError != null) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await _rideService.searchRides(
        _applied,
        after: next,
        hideDrivers: _blocked,
      );
      if (!mounted || generation != _generation) return;
      final known = {for (final r in _rides) r.id};
      setState(() {
        _rides = [..._rides, ...page.rides.where((r) => !known.contains(r.id))];
        _next = page.next;
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() => _moreError = e);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _retryMore() async {
    setState(() => _moreError = null);
    await _loadMore();
  }

  /// Searches [query] from the top.
  Future<void> _run(RideQuery query) async {
    setState(() {
      _applied = query;
      _isLoading = true;
      _rides = [];
      _next = null;
      _moreError = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    await _loadRides();
  }

  Future<void> _search() async {
    final from = _from.id, to = _to.id;
    await _run(
      _applied.copyWith(
        fromId: () => from,
        fromIsGovernorate: _from.isGovernorate,
        toId: () => to,
        toIsGovernorate: _to.isGovernorate,
        day: () => _date,
        // A part of the day needs a day.
        dayPart: _date == null ? () => null : null,
      ),
    );
    if (!mounted || _error != null) return;
    successHaptic();
    if (from != null && to != null) {
      await _remember((
        from: from,
        fromGov: _from.isGovernorate,
        to: to,
        toGov: _to.isGovernorate,
      ));
    }
  }

  Future<void> _searchRoute(_Route route) async {
    setState(() {
      _from = PlacePick(route.from, isGovernorate: route.fromGov);
      _to = PlacePick(route.to, isGovernorate: route.toGov);
    });
    await _search();
  }

  Future<void> _book(Ride ride) async {
    if (await bookRide(context, ride)) unawaited(_refresh());
  }

  /// Pull to refresh: the first page again, keeping the list until it
  /// arrives.
  Future<void> _refresh() async {
    _moreError = null;
    await _loadRides();
  }

  Future<void> _pickPlace({required bool from}) async {
    final loc = AppLocalizations.of(context);
    final picked = await showPlacePicker(
      context,
      title: from ? loc.departureCity : loc.arrivalCity,
      selectedId: from ? _from.id : _to.id,
    );
    if (picked == null || !mounted) return;
    setState(() => from ? _from = picked : _to = picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  void _clearAll() {
    setState(() {
      _from = const PlacePick.any();
      _to = const PlacePick.any();
      _date = null;
    });
    _run(const RideQuery());
  }

  String _name(PlacePick pick) {
    final loc = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final data = Localities.instance;
    final id = pick.id;
    if (id == null || data == null) return id ?? '';
    final name = data.nameOf(id, lang) ?? id;
    return pick.isGovernorate ? loc.placeGovernorate(name) : name;
  }

  String _routeLabel(_Route r) =>
      '${_name(PlacePick(r.from, isGovernorate: r.fromGov))}'
      ' – ${_name(PlacePick(r.to, isGovernorate: r.toGov))}';

  /// The rides by day (they come sorted by departure).
  List<(DateTime, List<Ride>)> _groups() {
    final groups = <(DateTime, List<Ride>)>[];
    for (final r in _rides) {
      final at = r.localDeparture;
      final day = DateTime(at.year, at.month, at.day);
      if (groups.isEmpty || groups.last.$1 != day) groups.add((day, []));
      groups.last.$2.add(r);
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups();
    final count = _rides.length;
    final hasData = _rides.isNotEmpty;
    final entrance = DateTime.now().isBefore(_loadedAt.add(_entranceWindow));
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader()),
            if (!_applied.isNarrowed) SliverToBoxAdapter(child: _buildRoutes()),
            SliverToBoxAdapter(
              child: _ResultsHeader(
                count: (_isLoading && !hasData) || (_error != null && !hasData)
                    ? null
                    : count,
                more: _next != null,
                activeFilters: _applied.filterCount,
                onFilters: _showFilters,
              ),
            ),
            if (_error != null && hasData)
              SliverToBoxAdapter(
                child: ErrorBanner(error: _error!, onRetry: _refresh),
              ),
            if (_isLoading && !hasData)
              const SliverToBoxAdapter(
                child: SkeletonList(
                  itemCount: 3,
                  itemHeight: RideCard.compactHeight,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    AppSpace.s16,
                    AppSpace.s8,
                    AppSpace.s16,
                    AppSpace.s16,
                  ),
                ),
              )
            else if (_error != null && !hasData)
              _FillRemaining(
                child: StateView.error(error: _error!, onRetry: _refresh),
              )
            else if (count == 0)
              _FillRemaining(child: _buildEmpty())
            else ...[
              _buildResults(groups, entrance),
              SliverToBoxAdapter(child: _buildMore()),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s24)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    const overlap = AppSpace.s56;
    final name = _firstName;
    return OverlapColumn(
      overlap: overlap,
      base: HeroHeader(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.hero,
          AppSpace.s20,
          AppSpace.hero,
          AppSpace.s24 + overlap,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name == null || name.isEmpty
                  ? loc.searchGreetingAlone
                  : loc.searchGreeting(name),
              style: AppType.body.copyWith(color: c.onHeroMuted),
            ),
            const SizedBox(height: AppSpace.s4),
            Semantics(
              header: true,
              child: Text(
                loc.searchTitle,
                style: AppType.title.copyWith(color: c.onHero),
              ),
            ),
          ],
        ),
      ),
      overlay: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpace.screen,
        ),
        child: FloatingCard(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.s4,
            AppSpace.s8,
            AppSpace.s4,
            AppSpace.s16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _FieldRow(
                          key: const Key('search_from'),
                          icon: Icons.trip_origin,
                          iconColor: c.action,
                          label: loc.searchFrom,
                          value: _from.id == null ? null : _name(_from),
                          placeholder: loc.departureCity,
                          onTap: () => _pickPlace(from: true),
                        ),
                        const _InsetDivider(),
                        _FieldRow(
                          key: const Key('search_to'),
                          icon: Icons.location_on_outlined,
                          iconColor: c.primary,
                          label: loc.searchTo,
                          value: _to.id == null ? null : _name(_to),
                          placeholder: loc.arrivalCity,
                          onTap: () => _pickPlace(from: false),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('search_swap'),
                    tooltip: loc.swapCities,
                    color: c.primary,
                    icon: const Icon(Icons.swap_vert, size: AppIconSize.md),
                    onPressed: () => setState(() {
                      final from = _from;
                      _from = _to;
                      _to = from;
                    }),
                  ),
                ],
              ),
              const _InsetDivider(),
              _FieldRow(
                key: const Key('search_date'),
                icon: Icons.calendar_today_outlined,
                iconColor: c.primary,
                label: loc.dateLabel,
                value: _date == null
                    ? null
                    : Formats.of(context).pickedDay(_date!),
                placeholder: loc.searchAnyDate,
                onTap: _pickDate,
                trailing: _date == null
                    ? null
                    : IconButton(
                        tooltip: loc.clearDate,
                        icon: const Icon(Icons.close, size: AppIconSize.sm),
                        color: c.muted,
                        onPressed: () => setState(() => _date = null),
                      ),
              ),
              const SizedBox(height: AppSpace.s12),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpace.s12,
                ),
                child: AppButton.primary(
                  key: const Key('search_submit'),
                  label: loc.searchAction,
                  icon: Icons.search,
                  loading: _isLoading && _rides.isEmpty && _error == null,
                  onPressed: _search,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Recent searches, then popular routes: one tap searches them.
  Widget _buildRoutes() {
    final loc = AppLocalizations.of(context);
    if (Localities.instance == null) return const SizedBox.shrink();
    Widget strip(String title, List<_Route> routes, String keyPrefix) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.screen,
            AppSpace.s16,
            AppSpace.screen,
            AppSpace.s8,
          ),
          child: Semantics(
            header: true,
            child: Text(
              title.toUpperCase(),
              style: AppType.caption.copyWith(
                color: context.colors.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpace.screen,
          ),
          child: Row(
            children: [
              for (final (i, r) in routes.indexed)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpace.s8),
                  child: ActionChip(
                    key: Key('${keyPrefix}_$i'),
                    avatar: Icon(
                      keyPrefix == 'recent' ? Icons.history : Icons.trending_up,
                      size: AppIconSize.sm,
                    ),
                    label: Text(_routeLabel(r)),
                    onPressed: () => _searchRoute(r),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_recent.isNotEmpty) strip(loc.searchRecent, _recent, 'recent'),
        strip(loc.searchPopularRoutes, _popular, 'popular'),
      ],
    );
  }

  Widget _buildResults(List<(DateTime, List<Ride>)> groups, bool entrance) {
    final fmt = Formats.of(context);
    final entries = <Object>[];
    for (final (day, rides) in groups) {
      entries.add(day);
      entries.addAll(rides);
    }
    var rideIndex = 0;
    final indexOf = <Ride, int>{
      for (final e in entries.whereType<Ride>()) e: rideIndex++,
    };
    return SliverPadding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpace.screen,
      ),
      sliver: SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final entry = entries[i];
          if (entry is DateTime) {
            return _DayHeader(label: fmt.pickedDay(entry));
          }
          final ride = entry as Ride;
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
            child: StaggeredEntrance(
              index: indexOf[ride]!,
              enabled: entrance,
              child: RideListItem(
                key: ValueKey('ride_card_${ride.id}'),
                ride: ride,
                onBook: () => _book(ride),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Under the list: a spinner while the next page loads, or a retry.
  Widget _buildMore() {
    final loc = AppLocalizations.of(context);
    if (_moreError != null) {
      return Padding(
        padding: const EdgeInsetsDirectional.all(AppSpace.screen),
        child: Column(
          children: [
            Text(
              loc.resultsLoadMoreError,
              style: AppType.body.copyWith(color: context.colors.muted),
            ),
            AppButton.text(
              key: const Key('results_retry_more'),
              label: loc.stateRetry,
              onPressed: _retryMore,
            ),
          ],
        ),
      );
    }
    if (_next == null) return const SizedBox.shrink();
    return const Padding(
      key: Key('results_loading_more'),
      padding: EdgeInsetsDirectional.all(AppSpace.s16),
      child: Center(
        child: SizedBox.square(
          dimension: AppIconSize.md,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    final loc = AppLocalizations.of(context);
    final narrowed = _applied.isNarrowed;
    return StateView.empty(
      icon: Icons.search_off,
      title: loc.noRidesFoundTitle,
      message: loc.noRidesFoundBody,
      actionLabel: narrowed ? loc.clearFilters : null,
      onAction: narrowed ? _clearAll : null,
    );
  }

  void _showFilters() {
    final loc = AppLocalizations.of(context);
    var ac = _applied.acOnly;
    var luggage = _applied.bigLuggage;
    var part = _applied.dayPart;
    showAppBottomSheet<void>(
      context: context,
      title: loc.filterOptions,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final c = sheetContext.colors;
          final hasDay = _date != null;
          // The part of the day needs a day: picked here, it also goes on
          // the search card.
          Future<void> pickDay() async {
            await _pickDate();
            if (_date != null) setSheet(() {});
          }

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  loc.time,
                  style: AppType.label.copyWith(color: c.onSurface),
                ),
                const SizedBox(height: AppSpace.s8),
                Wrap(
                  spacing: AppSpace.s8,
                  runSpacing: AppSpace.s8,
                  children: [
                    for (final (value, label) in [
                      (null, loc.all),
                      (DayPart.morning, loc.morning),
                      (DayPart.afternoon, loc.afternoon),
                      (DayPart.evening, loc.evening),
                    ])
                      // Disabled without a day; a tap on one asks for
                      // the day.
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: hasDay ? null : pickDay,
                        child: AppFilterChip(
                          key: Key('filter_time_${value?.name ?? 'all'}'),
                          label: label,
                          selected: hasDay && part == value,
                          onSelected: hasDay
                              ? (_) => setSheet(() => part = value)
                              : null,
                        ),
                      ),
                  ],
                ),
                if (!hasDay) ...[
                  const SizedBox(height: AppSpace.s8),
                  Container(
                    key: const Key('filter_time_hint'),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpace.s12,
                      AppSpace.s4,
                      AppSpace.s4,
                      AppSpace.s4,
                    ),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: AppRadius.mdAll,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_outlined,
                          size: AppIconSize.sm,
                          color: c.primary,
                        ),
                        const SizedBox(width: AppSpace.s8),
                        Expanded(
                          child: Text(
                            loc.filterTimeNeedsDate,
                            style: AppType.body.copyWith(
                              color: c.onPrimaryContainer,
                            ),
                          ),
                        ),
                        AppButton.text(
                          key: const Key('filter_pick_date'),
                          label: loc.filterPickDate,
                          onPressed: pickDay,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.s16),
                Text(
                  loc.filterComfort,
                  style: AppType.label.copyWith(color: c.onSurface),
                ),
                SwitchListTile(
                  key: const Key('filter_ac'),
                  contentPadding: EdgeInsetsDirectional.zero,
                  secondary: const Icon(Icons.ac_unit, size: AppIconSize.md),
                  title: Text(
                    loc.filterAc,
                    style: AppType.body.copyWith(color: c.onSurface),
                  ),
                  value: ac,
                  onChanged: (v) => setSheet(() => ac = v),
                ),
                SwitchListTile(
                  key: const Key('filter_luggage'),
                  contentPadding: EdgeInsetsDirectional.zero,
                  secondary: const Icon(
                    Icons.luggage_outlined,
                    size: AppIconSize.md,
                  ),
                  title: Text(
                    loc.filterLuggage,
                    style: AppType.body.copyWith(color: c.onSurface),
                  ),
                  value: luggage,
                  onChanged: (v) => setSheet(() => luggage = v),
                ),
                const SizedBox(height: AppSpace.s16),
                AppButton.primary(
                  key: const Key('filters_apply'),
                  label: loc.applyFilters,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _run(
                      _applied.copyWith(
                        // The filters apply to the day on the card.
                        day: () => _date,
                        dayPart: () => _date != null ? part : null,
                        acOnly: ac,
                        bigLuggage: luggage,
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpace.s8),
                Center(
                  child: AppButton.text(
                    key: const Key('filters_reset'),
                    label: loc.resetFilters,
                    onPressed: () => setSheet(() {
                      ac = false;
                      luggage = false;
                      part = null;
                    }),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Centres [child] in the space left below the results header. Unlike
/// SliverFillRemaining, it never asks [child] for its intrinsic height
/// (buttons measure their label with a LayoutBuilder).
class _FillRemaining extends StatelessWidget {
  const _FillRemaining({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => SliverToBoxAdapter(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: constraints.remainingPaintExtent,
        ),
        child: Center(child: child),
      ),
    ),
  );
}

/// A row of the search card: an icon, a small label and the value (or a
/// placeholder), the whole row tappable.
class _FieldRow extends StatelessWidget {
  const _FieldRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = value ?? placeholder;
    return Semantics(
      button: true,
      label: '$label, $shown',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpace.s56),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpace.s12,
              vertical: AppSpace.s8,
            ),
            child: Row(
              children: [
                Icon(icon, size: AppIconSize.sm, color: iconColor),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: AppType.caption.copyWith(color: c.muted),
                      ),
                      Text(
                        shown,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body.copyWith(
                          color: value == null ? c.muted : c.onSurface,
                          fontWeight: value == null
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InsetDivider extends StatelessWidget {
  const _InsetDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsetsDirectional.only(
      start: AppSpace.s12 + AppIconSize.sm + AppSpace.s12,
    ),
    child: Divider(height: 1),
  );
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({
    required this.count,
    required this.more,
    required this.activeFilters,
    required this.onFilters,
  });

  /// Null while nothing is known (first load, or an error with no data).
  final int? count;

  /// More pages to come: the count is "20+".
  final bool more;
  final int activeFilters;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.screen,
        AppSpace.s24,
        AppSpace.s8,
        AppSpace.s4,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    loc.availableRides,
                    style: AppType.heading.copyWith(color: c.onSurface),
                  ),
                ),
                if (count != null)
                  Text(
                    more ? loc.resultsMore(count!) : loc.results(count!),
                    style: AppType.caption.copyWith(
                      color: c.muted,
                      fontFeatures: AppType.tabular,
                    ),
                  ),
              ],
            ),
          ),
          AppButton.text(
            key: const Key('search_filters'),
            label: activeFilters > 0
                ? '${loc.filters} ($activeFilters)'
                : loc.filters,
            icon: Icons.tune,
            onPressed: onFilters,
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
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
}
