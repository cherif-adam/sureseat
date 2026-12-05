import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../core/error_messages.dart';
import '../core/formatters.dart';
import '../core/pricing.dart';
import '../data/localities.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../models/ride_draft.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../services/ride_service.dart';
import '../widgets/place_picker.dart';
import '../widgets/ride_list_item.dart';

/// The Publish tab: a ride in seven short steps, route → date and
/// time → seats → price → conditions → a word for passengers → review.
///
/// Nothing impossible can be published: two different towns from the
/// localities file, a departure at least 15 minutes ahead, 1 to 8 seats,
/// a price inside the cost-sharing range (Pricing). The phone number is
/// not asked until it can be stored privately (migration 0006).
class OfferRideScreen extends StatefulWidget {
  const OfferRideScreen({super.key, this.rideService, this.now});

  final RideService? rideService;

  /// The clock, for tests.
  final DateTime Function()? now;

  @override
  State<OfferRideScreen> createState() => _OfferRideScreenState();
}

enum _Step { route, when, seats, price, conditions, description, review }

class _OfferRideScreenState extends State<OfferRideScreen> {
  late final RideService _rides = widget.rideService ?? RideService();
  final _auth = AuthService();
  final _meeting = TextEditingController();
  final _description = TextEditingController();

  RideDraft _draft = RideDraft();
  _Step _step = _Step.route;
  String? _error;
  bool _submitting = false;
  String _driverName = '';

  DateTime _now() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  @override
  void dispose() {
    _meeting.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadName() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      final profile = await _auth.getUserProfile(user.id);
      if (mounted) setState(() => _driverName = profile.fullName);
    } on AppException {
      // The review card shows no name; publishing does not need it.
    }
  }

  // ── Price ───────────────────────────────────────────────────────────────

  /// Straight-line km between the two towns (null without a route).
  double? get _crowKm =>
      Localities.instance?.distanceKm(_draft.fromId, _draft.toId);

  double get _suggestion => Pricing.suggested(_crowKm ?? 0);

  (double, double) get _range => Pricing.range(_suggestion);

  double get _price => _draft.price ?? _suggestion;

  void _setPrice(double value) {
    final (min, max) = _range;
    setState(() => _draft.price = value.clamp(min, max).toDouble());
  }

  // ── Steps ───────────────────────────────────────────────────────────────

  /// The error that keeps [step] from going on, or null.
  String? _check(_Step step) {
    final loc = AppLocalizations.of(context);
    switch (step) {
      case _Step.route:
        if (!_draft.hasRoute) return loc.publishErrorRoute;
        if (_draft.sameTown) return loc.publishErrorSameTown;
      case _Step.when:
        if (_draft.departure == null) return loc.publishErrorWhen;
        if (!_draft.isFuture(_now())) return loc.publishErrorPast;
      default:
        break;
    }
    return null;
  }

  void _next() {
    final error = _check(_step);
    setState(() => _error = error);
    if (error != null) return;
    if (_step == _Step.review) {
      _publish();
      return;
    }
    setState(() => _step = _Step.values[_step.index + 1]);
  }

  void _back() {
    if (_step.index == 0) return;
    setState(() {
      _error = null;
      _step = _Step.values[_step.index - 1];
    });
  }

  void _goTo(_Step step) => setState(() {
    _error = null;
    _step = step;
  });

  Future<void> _publish() async {
    final loc = AppLocalizations.of(context);
    // The clock moved while the driver filled the steps.
    for (final step in [_Step.route, _Step.when]) {
      final error = _check(step);
      if (error != null) {
        setState(() {
          _step = step;
          _error = error;
        });
        return;
      }
    }
    final user = _auth.currentUser;
    final data = Localities.instance;
    if (user == null || data == null) return;
    _draft
      ..price = _price
      ..meetingPoint = _meeting.text
      ..description = _description.text;
    setState(() => _submitting = true);
    try {
      await _rides.publishRide(_draft.toRow(data, user.id));
      if (!mounted) return;
      successHaptic();
      await _showSuccess();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, errorMessage(loc, e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showSuccess() {
    final loc = AppLocalizations.of(context);
    final from = placeName(context, _draft.fromId, '');
    final to = placeName(context, _draft.toId, '');
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AppDialog(
        icon: Icons.check_circle_outline,
        title: loc.successTitle,
        message: loc.successMessage(from, to),
        actions: [
          AppButton.primary(
            key: const Key('offer_success_trips'),
            label: loc.offerSuccessTrips,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _reset();
              AppNav.showTrips(context, driver: true);
            },
          ),
        ],
      ),
    );
  }

  /// Back to an empty first step for the next ride (the tab stays alive).
  void _reset() => setState(() {
    _draft = RideDraft();
    _meeting.clear();
    _description.clear();
    _step = _Step.route;
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final last = _step == _Step.review;
    return PopScope(
      // Android back goes to the previous step first.
      canPop: _step.index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header()),
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpace.screen,
                AppSpace.s16,
                AppSpace.screen,
                AppSpace.s24,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KeyedSubtree(key: ValueKey(_step), child: _body()),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpace.s12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          key: const Key('offer_error'),
                          style: AppType.body.copyWith(
                            color: context.colors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.screen,
              AppSpace.s8,
              AppSpace.screen,
              AppSpace.s12,
            ),
            child: Row(
              children: [
                if (_step.index > 0) ...[
                  Expanded(
                    child: AppButton.secondary(
                      key: const Key('offer_back'),
                      label: loc.back,
                      onPressed: _submitting ? null : _back,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                ],
                Expanded(
                  flex: 2,
                  child: AppButton.primary(
                    key: const Key('offer_next'),
                    label: last ? loc.publishRide : loc.continueAction,
                    loading: _submitting,
                    onPressed: _submitting ? null : _next,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _stepTitle(AppLocalizations loc, _Step step) => switch (step) {
    _Step.route => loc.stepRoute,
    _Step.when => loc.publishStepWhen,
    _Step.seats => loc.publishStepSeats,
    _Step.price => loc.publishStepPrice,
    _Step.conditions => loc.publishStepConditions,
    _Step.description => loc.publishStepDescription,
    _Step.review => loc.publishStepReview,
  };

  Widget _header() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final total = _Step.values.length;
    return HeroHeader(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpace.hero,
        AppSpace.s20,
        AppSpace.hero,
        AppSpace.s20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            loc.publishStepOf(_step.index + 1, total),
            key: const Key('offer_step'),
            style: AppType.body.copyWith(color: c.onHeroMuted),
          ),
          const SizedBox(height: AppSpace.s4),
          Semantics(
            header: true,
            child: Text(
              _stepTitle(loc, _step),
              style: AppType.title.copyWith(color: c.onHero),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              for (var i = 0; i < total; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsetsDirectional.only(
                      end: i == total - 1 ? 0 : AppSpace.s4,
                    ),
                    decoration: BoxDecoration(
                      color: i <= _step.index ? c.heroAccent : c.heroControl,
                      borderRadius: AppRadius.smAll,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body() => switch (_step) {
    _Step.route => _routeStep(),
    _Step.when => _whenStep(),
    _Step.seats => _seatsStep(),
    _Step.price => _priceStep(),
    _Step.conditions => _conditionsStep(),
    _Step.description => _descriptionStep(),
    _Step.review => _reviewStep(),
  };

  // ── 1. Route ────────────────────────────────────────────────────────────

  Future<void> _pick({required bool from}) async {
    final loc = AppLocalizations.of(context);
    final picked = await showPlacePicker(
      context,
      title: from ? loc.departureCity : loc.arrivalCity,
      selectedId: from ? _draft.fromId : _draft.toId,
      townsOnly: true,
    );
    final id = picked?.id;
    if (id == null || !mounted) return;
    setState(() {
      from ? _draft.fromId = id : _draft.toId = id;
      _draft.price = null; // a new distance, a new suggestion
      _error = null;
    });
  }

  Widget _routeStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.s4,
            AppSpace.s4,
            AppSpace.s4,
            AppSpace.s4,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    _ChoiceRow(
                      key: const Key('offer_from'),
                      icon: Icons.trip_origin,
                      iconColor: c.action,
                      label: loc.departure,
                      value: _draft.fromId == null
                          ? null
                          : placeName(context, _draft.fromId, ''),
                      placeholder: loc.departureCity,
                      onTap: () => _pick(from: true),
                    ),
                    const Divider(height: 1),
                    _ChoiceRow(
                      key: const Key('offer_to'),
                      icon: Icons.location_on_outlined,
                      iconColor: c.primary,
                      label: loc.arrival,
                      value: _draft.toId == null
                          ? null
                          : placeName(context, _draft.toId, ''),
                      placeholder: loc.arrivalCity,
                      onTap: () => _pick(from: false),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('offer_swap'),
                tooltip: loc.swapCities,
                color: c.primary,
                icon: const Icon(Icons.swap_vert, size: AppIconSize.md),
                onPressed: () => setState(() {
                  final from = _draft.fromId;
                  _draft.fromId = _draft.toId;
                  _draft.toId = from;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        AppTextField(
          key: const Key('offer_meeting'),
          controller: _meeting,
          label: loc.publishMeetingPoint,
          hint: loc.publishMeetingHint,
          icon: Icons.place_outlined,
          maxLength: RideDraft.maxMeetingPoint,
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }

  // ── 2. Date and time ────────────────────────────────────────────────────

  DateTime get _today {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<void> _pickOtherDay() async {
    final today = _today;
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.day ?? today.add(const Duration(days: 2)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
    );
    if (picked != null && mounted) {
      setState(() {
        _draft.day = picked;
        _error = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final soon = _now().add(const Duration(hours: 1));
    final picked = await showTimePicker(
      context: context,
      initialTime: _draft.hour == null
          ? TimeOfDay(hour: soon.hour, minute: 0)
          : TimeOfDay(hour: _draft.hour!, minute: _draft.minute!),
    );
    if (picked != null && mounted) {
      setState(() {
        _draft
          ..hour = picked.hour
          ..minute = picked.minute;
        _error = null;
      });
    }
  }

  Widget _whenStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final today = _today;
    final tomorrow = today.add(const Duration(days: 1));
    final day = _draft.day;
    final other = day != null && day != today && day != tomorrow;
    final at = _draft.departure;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            loc.dateLabel,
            style: AppType.label.copyWith(color: c.onSurface),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              AppFilterChip(
                key: const Key('offer_day_today'),
                label: loc.today,
                selected: day == today,
                onSelected: (_) => setState(() {
                  _draft.day = today;
                  _error = null;
                }),
              ),
              AppFilterChip(
                key: const Key('offer_day_tomorrow'),
                label: loc.tomorrow,
                selected: day == tomorrow,
                onSelected: (_) => setState(() {
                  _draft.day = tomorrow;
                  _error = null;
                }),
              ),
              AppFilterChip(
                key: const Key('offer_day_other'),
                label: other ? fmt.pickedDay(day) : loc.publishOtherDay,
                icon: Icons.calendar_today_outlined,
                selected: other,
                onSelected: (_) => _pickOtherDay(),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          Text(loc.time, style: AppType.label.copyWith(color: c.onSurface)),
          const SizedBox(height: AppSpace.s8),
          _ChoiceRow(
            key: const Key('offer_time'),
            icon: Icons.schedule,
            iconColor: c.primary,
            label: loc.departureTime,
            value: _draft.hour == null
                ? null
                : fmt.time(DateTime(2000, 1, 1, _draft.hour!, _draft.minute!)),
            placeholder: loc.publishPickTime,
            onTap: _pickTime,
          ),
          if (at != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              '${fmt.pickedDay(at)} · ${fmt.time(at)}',
              key: const Key('offer_when_summary'),
              style: AppType.body.copyWith(
                color: c.muted,
                fontFeatures: AppType.tabular,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── 3. Seats ────────────────────────────────────────────────────────────

  Widget _seatsStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final seats = _draft.seats;
    return AppCard(
      child: Column(
        children: [
          Text(
            loc.publishSeatsHint,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: c.onSurface),
          ),
          const SizedBox(height: AppSpace.s16),
          _Stepper(
            minusKey: const Key('offer_seats_minus'),
            plusKey: const Key('offer_seats_plus'),
            valueKey: const Key('offer_seats'),
            value: '$seats',
            minusTooltip: loc.bookingSeatsFewer,
            plusTooltip: loc.bookingSeatsMore,
            onMinus: seats > 1 ? () => setState(() => _draft.seats--) : null,
            onPlus: seats < RideDraft.maxSeats
                ? () => setState(() => _draft.seats++)
                : null,
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            loc.seatsAvailable(seats),
            style: AppType.body.copyWith(color: c.muted),
          ),
        ],
      ),
    );
  }

  // ── 4. Price ────────────────────────────────────────────────────────────

  Widget _priceStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final (min, max) = _range;
    final price = _price;
    final km = _crowKm;
    return AppCard(
      child: Column(
        children: [
          _Stepper(
            minusKey: const Key('offer_price_minus'),
            plusKey: const Key('offer_price_plus'),
            valueKey: const Key('offer_price'),
            value: fmt.price(price),
            minusTooltip: loc.publishPriceLower,
            plusTooltip: loc.publishPriceHigher,
            onMinus: price > min ? () => _setPrice(price - Pricing.step) : null,
            onPlus: price < max ? () => _setPrice(price + Pricing.step) : null,
          ),
          Text(
            loc.pricePerSeat,
            style: AppType.caption.copyWith(color: c.muted),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(
            loc.publishPriceRange(fmt.price(min), fmt.price(max)),
            key: const Key('offer_price_range'),
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: c.onSurfaceVariant),
          ),
          if (km != null) ...[
            const SizedBox(height: AppSpace.s4),
            Text(
              loc.distanceAbout(Pricing.roadKm(km).round().toString()),
              style: AppType.caption.copyWith(color: c.muted),
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          AppButton.text(
            key: const Key('offer_price_suggested'),
            label: loc.publishPriceSuggested(fmt.price(_suggestion)),
            onPressed: price == _suggestion
                ? null
                : () => setState(() => _draft.price = null),
          ),
        ],
      ),
    );
  }

  // ── 5. Conditions ───────────────────────────────────────────────────────

  Widget _conditionsStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    Widget toggle(
      Key key,
      IconData icon,
      String label,
      bool value,
      ValueChanged<bool> onChanged,
    ) => SwitchListTile(
      key: key,
      contentPadding: EdgeInsetsDirectional.zero,
      secondary: Icon(icon, size: AppIconSize.md),
      title: Text(label, style: AppType.body.copyWith(color: c.onSurface)),
      value: value,
      onChanged: (v) => setState(() => onChanged(v)),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          toggle(
            const Key('offer_pref_ac'),
            Icons.ac_unit,
            loc.prefAc,
            _draft.hasAc,
            (v) => _draft.hasAc = v,
          ),
          toggle(
            const Key('offer_pref_smoking'),
            Icons.smoking_rooms,
            loc.prefSmoking,
            _draft.smokingAllowed,
            (v) => _draft.smokingAllowed = v,
          ),
          toggle(
            const Key('offer_pref_pets'),
            Icons.pets,
            loc.prefPets,
            _draft.petsAllowed,
            (v) => _draft.petsAllowed = v,
          ),
          toggle(
            const Key('offer_pref_two_back'),
            Icons.airline_seat_recline_normal,
            loc.prefMaxTwoBack,
            _draft.maxTwoBack,
            (v) => _draft.maxTwoBack = v,
          ),
          const SizedBox(height: AppSpace.s12),
          Text(
            loc.publishLuggage,
            style: AppType.label.copyWith(color: c.onSurface),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final (value, label) in [
                ('small', loc.prefLuggageSmall),
                ('medium', loc.prefLuggageMedium),
                ('large', loc.prefLuggageLarge),
              ])
                AppFilterChip(
                  key: Key('offer_luggage_$value'),
                  label: label,
                  selected: _draft.luggage == value,
                  onSelected: (_) => setState(() => _draft.luggage = value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 6. Description ──────────────────────────────────────────────────────

  Widget _descriptionStep() {
    final loc = AppLocalizations.of(context);
    return AppTextField(
      key: const Key('offer_description'),
      controller: _description,
      label: loc.description,
      hint: loc.publishDescriptionHint,
      maxLines: 5,
      maxLength: RideDraft.maxDescription,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
    );
  }

  // ── 7. Review ───────────────────────────────────────────────────────────

  /// The ride as passengers will see it.
  Ride _preview() {
    final data = Localities.instance;
    final at = _draft.departure ?? _now();
    final meeting = _meeting.text.trim();
    final text = _description.text.trim();
    return Ride(
      id: 'draft',
      driverId: _auth.currentUser?.id ?? '',
      driverName: _driverName,
      driverInitials: '',
      departure: data?.place(_draft.fromId)?.fr ?? '',
      destination: data?.place(_draft.toId)?.fr ?? '',
      time: '',
      rideDate: at,
      price: '',
      availableSeats: _draft.seats,
      driverRating: 0,
      avatarColor: context.colors.primary,
      description: text.isEmpty ? null : text,
      createdAt: _now(),
      departureAt: at,
      seatsTotal: _draft.seats,
      priceTnd: _price,
      originId: _draft.fromId,
      destinationId: _draft.toId,
      meetingPoint: meeting.isEmpty ? null : meeting,
      hasAc: _draft.hasAc,
      luggage: _draft.luggage,
      smokingAllowed: _draft.smokingAllowed,
      petsAllowed: _draft.petsAllowed,
      maxTwoBack: _draft.maxTwoBack,
    );
  }

  Widget _reviewStep() {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final ride = _preview();
    Widget edit(_Step step, IconData icon, String title, String value) =>
        AppListRow(
          key: Key('offer_edit_${step.name}'),
          icon: icon,
          title: title,
          subtitle: value,
          trailing: Text(
            loc.publishEdit,
            style: AppType.label.copyWith(color: c.primary),
          ),
          onTap: () => _goTo(step),
        );
    final meeting = ride.meetingPoint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RideCardFor(
          key: const Key('offer_preview'),
          ride: ride,
          detailed: true,
        ),
        const SizedBox(height: AppSpace.s12),
        AppCard(
          padding: EdgeInsetsDirectional.zero,
          child: Column(
            children: [
              edit(
                _Step.route,
                Icons.place_outlined,
                loc.detailsMeetingPoint,
                meeting ?? loc.detailsMeetingUnknown,
              ),
              const Divider(height: 1),
              edit(
                _Step.seats,
                Icons.event_seat_outlined,
                loc.publishStepSeats,
                loc.seatsAvailable(_draft.seats),
              ),
              const Divider(height: 1),
              edit(
                _Step.conditions,
                Icons.tune,
                loc.publishStepConditions,
                [
                  _draft.hasAc ? loc.prefAc : loc.prefNoAc,
                  switch (_draft.luggage) {
                    'large' => loc.prefLuggageLarge,
                    'medium' => loc.prefLuggageMedium,
                    _ => loc.prefLuggageSmall,
                  },
                  _draft.smokingAllowed ? loc.prefSmoking : loc.prefNoSmoking,
                  _draft.petsAllowed ? loc.prefPets : loc.prefNoPets,
                  if (_draft.maxTwoBack) loc.prefMaxTwoBack,
                ].join(' · '),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, size: AppIconSize.sm, color: c.muted),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                loc.publishReviewHint,
                style: AppType.caption.copyWith(color: c.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A tappable row: an icon, a small label and the value or a placeholder.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? value;
  final String placeholder;
  final VoidCallback onTap;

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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// − value +, with tooltips; a null callback disables its button.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.minusKey,
    required this.plusKey,
    required this.valueKey,
    required this.value,
    required this.minusTooltip,
    required this.plusTooltip,
    required this.onMinus,
    required this.onPlus,
  });

  final Key minusKey;
  final Key plusKey;
  final Key valueKey;
  final String value;
  final String minusTooltip;
  final String plusTooltip;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          key: minusKey,
          tooltip: minusTooltip,
          onPressed: onMinus,
          icon: const Icon(Icons.remove, size: AppIconSize.md),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: AppSpace.s48 * 2),
            child: Text(
              value,
              key: valueKey,
              textAlign: TextAlign.center,
              style: AppType.display.copyWith(
                color: c.onSurface,
                fontFeatures: AppType.tabular,
              ),
            ),
          ),
        ),
        IconButton.outlined(
          key: plusKey,
          tooltip: plusTooltip,
          onPressed: onPlus,
          icon: const Icon(Icons.add, size: AppIconSize.md),
        ),
      ],
    );
  }
}
