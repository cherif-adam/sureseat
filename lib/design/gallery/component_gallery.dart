import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/directional_icons.dart';
import '../../core/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/state_views.dart';
import '../design.dart';

// l10n-ignore-start: developer-only gallery; component texts come from ARB
/// One component group in the gallery (and one golden file per direction).
class GallerySection {
  const GallerySection(this.id, this.title, this.builder);

  /// File-name friendly id, used by the golden tests.
  final String id;

  /// Shown above the group (developer-facing, not translated).
  final String title;
  final WidgetBuilder builder;
}

/// Every design-system component, basics first. The golden
/// tests (test/design/) render each section left to right and right to
/// left, so the gallery and the goldens can't drift apart.
final List<GallerySection> gallerySections = [
  GallerySection('colors', 'Colour tokens', (_) => const _ColorSwatches()),
  GallerySection('typography', 'Type scale', (_) => const _TypeScale()),
  GallerySection('buttons', 'Buttons', (_) => const _Buttons()),
  GallerySection('text_fields', 'Text fields', (_) => const _TextFields()),
  GallerySection('chips', 'Chips and filter chips', (_) => const _Chips()),
  GallerySection('app_bar', 'App bar', (_) => const _AppBarDemo()),
  GallerySection('cards', 'Cards and list rows', (_) => const _Cards()),
  GallerySection('badges', 'Status badges and avatars', (_) => const _Badges()),
  GallerySection(
    'overlays',
    'Sheet, dialog, snack bar',
    (_) => const _Overlays(),
  ),
  GallerySection('states', 'State views', (_) => const _States()),
  // Composite components built on the basics above.
  GallerySection('hero_header', 'Hero header', (_) => const _HeroDemo()),
  GallerySection('route_motif', 'Route motif', (_) => const _MotifDemo()),
  GallerySection(
    'floating_card',
    'Floating card',
    (_) => const _FloatingCardDemo(),
  ),
  GallerySection('ride_card', 'Ride card', (_) => const _RideCardDemo()),
  GallerySection(
    'navigation_bar',
    'Navigation bar',
    (_) => const _NavigationBarDemo(),
  ),
  GallerySection(
    'segmented_control',
    'Segmented control',
    (_) => const _SegmentedDemo(),
  ),
];

/// The gallery screen. Debug builds only: Profile shows its entry only when
/// [kDebugMode] is true, so release builds tree-shake it away.
class ComponentGalleryScreen extends StatefulWidget {
  const ComponentGalleryScreen({super.key});

  @override
  State<ComponentGalleryScreen> createState() => _ComponentGalleryScreenState();
}

class _ComponentGalleryScreenState extends State<ComponentGalleryScreen> {
  Locale _locale = const Locale('fr');

  @override
  Widget build(BuildContext context) {
    assert(kDebugMode, 'The gallery is for debug builds only');
    return Scaffold(
      appBar: AppTopBar(
        title: 'Design system',
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'fr', label: Text('FR')),
                ButtonSegment(value: 'en', label: Text('EN')),
                ButtonSegment(value: 'ar', label: Text('AR')),
              ],
              selected: {_locale.languageCode},
              onSelectionChanged: (s) => setState(
                () => _locale = s.first == 'ar'
                    ? const Locale('ar', 'TN')
                    : Locale(s.first),
              ),
            ),
          ),
        ),
      ),
      body: Localizations.override(
        context: context,
        locale: _locale,
        child: ListView(
          padding: const EdgeInsetsDirectional.all(AppSpace.s16),
          children: [
            for (final section in gallerySections)
              GallerySectionView(section: section),
          ],
        ),
      ),
    );
  }
}

/// A section: its title and its components.
class GallerySectionView extends StatelessWidget {
  const GallerySectionView({super.key, required this.section});

  final GallerySection section;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            section.title.toUpperCase(),
            style: AppType.label.copyWith(color: c.muted),
          ),
          const SizedBox(height: AppSpace.s12),
          Builder(builder: section.builder),
        ],
      ),
    );
  }
}

class _Gap extends StatelessWidget {
  const _Gap();
  @override
  Widget build(BuildContext context) => const SizedBox(height: AppSpace.s12);
}

class _ColorSwatches extends StatelessWidget {
  const _ColorSwatches();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final swatches = <(String, Color, Color)>[
      ('primary', c.primary, c.onPrimary),
      ('secondary', c.secondary, c.onSecondary),
      ('accent', c.accent, c.primary),
      ('action', c.action, c.onAction),
      ('heroEnd', c.heroEnd, c.onHero),
      ('sand', c.sand, c.onSurface),
      ('success', c.success, c.onSuccess),
      ('warning', c.warning, c.onWarning),
      ('danger', c.danger, c.onDanger),
      ('surface', c.surface, c.onSurface),
      ('background', c.background, c.onSurfaceVariant),
      ('muted', c.muted, c.onPrimary),
      ('primaryCont.', c.primaryContainer, c.onPrimaryContainer),
      ('successCont.', c.successContainer, c.success),
      ('dangerCont.', c.dangerContainer, c.danger),
    ];
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        for (final (name, bg, fg) in swatches)
          Container(
            width: 92,
            height: 56,
            padding: const EdgeInsetsDirectional.all(AppSpace.s8),
            alignment: AlignmentDirectional.bottomStart,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: AppRadius.smAll,
              border: Border.all(color: c.border),
            ),
            child: Text(
              name,
              textDirection: TextDirection.ltr,
              style: AppType.caption.copyWith(color: fg),
            ),
          ),
      ],
    );
  }
}

class _TypeScale extends StatelessWidget {
  const _TypeScale();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loc.appName, style: AppType.display.copyWith(color: c.onSurface)),
        Text(
          loc.searchTitle,
          style: AppType.title.copyWith(color: c.onSurface),
        ),
        Text(
          loc.availableRides,
          style: AppType.heading.copyWith(color: c.onSurface),
        ),
        Text(
          loc.noRidesFoundBody,
          style: AppType.body.copyWith(color: c.onSurfaceVariant),
        ),
        Text(
          loc.departureCity,
          style: AppType.label.copyWith(color: c.onSurface),
        ),
        Text(
          loc.descriptionHelp,
          style: AppType.caption.copyWith(color: c.muted),
        ),
      ],
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton.primary(
          label: loc.findRide,
          icon: Icons.search_rounded,
          onPressed: () {},
        ),
        const _Gap(),
        AppButton.secondary(label: loc.offerRide, onPressed: () {}),
        const _Gap(),
        AppButton.danger(
          label: loc.signOut,
          icon: DirectionalIcons.logout,
          onPressed: () {},
        ),
        const _Gap(),
        AppButton.primary(
          label: loc.publishRide,
          loading: true,
          onPressed: () {},
        ),
        const _Gap(),
        AppButton.primary(label: loc.bookAction, onPressed: null),
        const _Gap(),
        Wrap(
          spacing: AppSpace.s8,
          children: [
            AppButton.text(label: loc.cancel, onPressed: () {}),
            AppButton.text(
              label: loc.resetFilters,
              icon: Icons.refresh_rounded,
              onPressed: () {},
            ),
          ],
        ),
      ],
    );
  }
}

class _TextFields extends StatelessWidget {
  const _TextFields();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: loc.fullNameLabel,
          hint: loc.fullNameHint,
          icon: Icons.person_outline_rounded,
        ),
        const _Gap(),
        AppTextField(
          label: loc.emailLabel,
          hint: loc.emailHint,
          icon: Icons.mail_outline_rounded,
          initialValue: 'sami@exemple',
          textDirection: TextDirection.ltr,
          errorText: loc.emailInvalid,
        ),
        const _Gap(),
        AppTextField(
          label: loc.description,
          hint: loc.descriptionHint,
          helper: loc.descriptionHelp,
          maxLength: 200,
          maxLines: 2,
        ),
        const _Gap(),
        AppTextField.password(label: loc.passwordLabel),
        const _Gap(),
        AppSearchField(hint: loc.departureCity),
      ],
    );
  }
}

class _Chips extends StatefulWidget {
  const _Chips();

  @override
  State<_Chips> createState() => _ChipsState();
}

class _ChipsState extends State<_Chips> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final filters = [loc.all, loc.morning, loc.afternoon, loc.evening];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            AppChip(label: loc.seatsLeft(3), icon: Icons.event_seat_outlined),
            AppChip(label: loc.dailyBadge, icon: Icons.repeat_rounded),
          ],
        ),
        Wrap(
          spacing: AppSpace.s8,
          children: [
            for (var i = 0; i < filters.length; i++)
              AppFilterChip(
                label: filters[i],
                selected: i == _selected,
                onSelected: (_) => setState(() => _selected = i),
              ),
          ],
        ),
      ],
    );
  }
}

class _AppBarDemo extends StatelessWidget {
  const _AppBarDemo();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: SizedBox(
        height: kToolbarHeight,
        child: AppTopBar(
          title: loc.myRidesTitle,
          leading: const BackButton(),
          actions: [
            IconButton(
              tooltip: loc.filters,
              onPressed: () {},
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          onTap: () {},
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.availableRides,
                style: AppType.heading.copyWith(color: c.onSurface),
              ),
              const SizedBox(height: AppSpace.s4),
              Text(
                loc.noRidesFoundBody,
                style: AppType.body.copyWith(color: c.onSurfaceVariant),
              ),
            ],
          ),
        ),
        const _Gap(),
        AppCard(
          elevation: AppCardElevation.flat,
          padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpace.s4),
          child: Column(
            children: [
              AppListRow(
                icon: Icons.person_outline_rounded,
                title: loc.personalInfo,
                subtitle: loc.personalInfoDesc,
                onTap: () {},
              ),
              const AppDivider(),
              AppListRow(
                icon: Icons.history_rounded,
                title: loc.history,
                subtitle: loc.historyDesc,
                onTap: () {},
              ),
              const AppDivider(),
              AppListRow(
                icon: DirectionalIcons.logout,
                title: loc.signOut,
                destructive: true,
                onTap: () {},
              ),
            ],
          ),
        ),
        const _Gap(),
        AppDivider(label: loc.orDivider),
      ],
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            StatusBadge(label: loc.statusPending, tone: StatusTone.warning),
            StatusBadge(label: loc.statusAccepted, tone: StatusTone.success),
            StatusBadge(label: loc.statusRejected, tone: StatusTone.danger),
            StatusBadge(label: loc.statusCancelled, tone: StatusTone.neutral),
            StatusBadge(
              label: loc.dailyBadge,
              tone: StatusTone.info,
              icon: Icons.repeat_rounded,
            ),
          ],
        ),
        const _Gap(),
        Row(
          children: [
            AppAvatar(name: arabic ? 'سامي بن علي' : 'Sami Ben Ali'),
            const SizedBox(width: AppSpace.s12),
            AppAvatar(name: arabic ? 'ليلى' : 'Leïla', size: 48),
            const SizedBox(width: AppSpace.s12),
            const AppAvatar(name: 'Adam Cherif', size: 64),
          ],
        ),
      ],
    );
  }
}

class _Overlays extends StatelessWidget {
  const _Overlays();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The sheet and dialog as they look open, then buttons that open
        // the real ones.
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppRadius.lgAll,
            boxShadow: AppElevation.level2,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpace.s16),
            child: AppSheet(
              title: loc.filters,
              child: Text(
                loc.filterOptions,
                style: AppType.body.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          ),
        ),
        const _Gap(),
        AppDialog(
          title: loc.deleteRideTitle,
          message: loc.deleteRideBody,
          icon: Icons.delete_outline_rounded,
          destructive: true,
          actions: [
            AppButton.text(label: loc.cancel, onPressed: () {}),
            AppButton.danger(
              label: loc.delete,
              expand: false,
              onPressed: () {},
            ),
          ],
        ),
        const _Gap(),
        AppSnackbarPreview(
          message: loc.profileUpdated,
          tone: StatusTone.success,
        ),
        const SizedBox(height: AppSpace.s8),
        AppSnackbarPreview(message: loc.errorNetwork, tone: StatusTone.danger),
        const _Gap(),
        Wrap(
          spacing: AppSpace.s8,
          children: [
            AppButton.text(
              label: loc.filters,
              expand: false,
              onPressed: () => showAppBottomSheet<void>(
                context: context,
                title: loc.filters,
                builder: (_) => Text(loc.filterOptions),
              ),
            ),
            AppButton.text(
              label: loc.delete,
              onPressed: () => showAppConfirmDialog(
                context: context,
                title: loc.deleteRideTitle,
                message: loc.deleteRideBody,
                confirmLabel: loc.delete,
                cancelLabel: loc.cancel,
                destructive: true,
              ),
            ),
            AppButton.text(
              label: loc.bookAction,
              onPressed: () => AppSnackbar.success(context, loc.profileUpdated),
            ),
          ],
        ),
      ],
    );
  }
}

class _States extends StatelessWidget {
  const _States();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ErrorBanner(
          error: const SocketException('offline'),
          onRetry: () async {},
        ),
        const _Gap(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: c.background,
            borderRadius: AppRadius.lgAll,
          ),
          child: StateView.empty(
            icon: Icons.directions_car_outlined,
            title: loc.noRidesFoundTitle,
            message: loc.noRidesFoundBody,
            actionLabel: loc.clearFilters,
            onAction: () {},
          ),
        ),
        const _Gap(),
        const SizedBox(
          height: 120,
          child: SkeletonList(itemCount: 1, itemHeight: 88),
        ),
      ],
    );
  }
}

bool _arabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

class _HeroDemo extends StatelessWidget {
  const _HeroDemo();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        child: HeroHeader(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.searchGreeting(
                  _arabic(context) ? '\u0633\u0627\u0645\u064a' : 'Sami',
                ),
                style: AppType.body.copyWith(color: c.onHeroMuted),
              ),
              const SizedBox(height: AppSpace.s4),
              Text(
                loc.searchTitle,
                style: AppType.title.copyWith(color: c.onHero),
              ),
              const SizedBox(height: AppSpace.s32),
            ],
          ),
        ),
      ),
    );
  }
}

class _MotifDemo extends StatelessWidget {
  const _MotifDemo();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: AppRadius.mdAll,
          child: SizedBox(
            height: 120,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: c.heroGradient),
              child: const RouteMotif.hero(placement: MotifPlacement.around),
            ),
          ),
        ),
        const _Gap(),
        const Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            RouteMotif.illustration(icon: Icons.search_off),
            RouteMotif.illustration(icon: Icons.wifi_off),
          ],
        ),
      ],
    );
  }
}

class _FloatingCardDemo extends StatelessWidget {
  const _FloatingCardDemo();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return FloatingCard(
      child: Row(
        children: [
          Icon(Icons.trip_origin, size: AppIconSize.sm, color: c.action),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc.searchFrom,
                  style: AppType.caption.copyWith(color: c.muted),
                ),
                Text(
                  loc.departureCity,
                  style: AppType.body.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RideCardDemo extends StatelessWidget {
  const _RideCardDemo();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final fmt = Formats.of(context);
    final driver = _arabic(context)
        ? '\u0633\u0627\u0645\u064a \u0628\u0646 \u0639\u0644\u064a'
        : 'Sami Ben Ali';
    RideCard card({int seats = 3, bool detailed = false, Widget? actions}) =>
        RideCard(
          variant: detailed
              ? RideCardVariant.detailed
              : RideCardVariant.compact,
          departureTime: '07:30',
          from: 'Tunis',
          to: 'Sousse',
          price: fmt.price(12),
          priceCaption: loc.pricePerSeat,
          driverName: driver,
          seatsLabel: loc.seatsLeft(seats),
          seatsFull: seats == 0,
          dateLabel: loc.tomorrow,
          description: detailed ? loc.descriptionHelp : null,
          tags: [
            if (detailed)
              StatusBadge(
                label: loc.dailyBadge,
                tone: StatusTone.info,
                icon: Icons.repeat,
              ),
          ],
          semanticLabel: loc.rideSummary(
            '07:30',
            'Tunis',
            'Sousse',
            fmt.price(12),
            RideCard.firstName(driver),
            loc.seatsLeft(seats),
          ),
          actions: actions,
          onTap: () {},
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card(
          actions: Wrap(
            spacing: AppSpace.s4,
            children: [
              AppButton.text(
                label: loc.contactAction,
                icon: Icons.chat_bubble_outline,
                onPressed: () {},
              ),
              AppButton.secondary(
                label: loc.bookAction,
                expand: false,
                onPressed: () {},
              ),
            ],
          ),
        ),
        const _Gap(),
        card(
          seats: 0,
          actions: AppButton.secondary(
            label: loc.bookAction,
            expand: false,
            onPressed: null,
          ),
        ),
        const _Gap(),
        card(detailed: true),
      ],
    );
  }
}

class _NavigationBarDemo extends StatefulWidget {
  const _NavigationBarDemo();

  @override
  State<_NavigationBarDemo> createState() => _NavigationBarDemoState();
}

class _NavigationBarDemoState extends State<_NavigationBarDemo> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: AppNavigationBar(
          selectedIndex: _index,
          onSelected: (i) => setState(() => _index = i),
          destinations: [
            AppNavDestination(
              icon: Icons.search_outlined,
              selectedIcon: Icons.search,
              label: loc.navSearch,
            ),
            AppNavDestination(
              icon: Icons.add,
              selectedIcon: Icons.add,
              label: loc.navPublish,
              emphasized: true,
            ),
            AppNavDestination(
              icon: Icons.route_outlined,
              selectedIcon: Icons.route,
              label: loc.navTrips,
            ),
            // The badge slot, shown here with a count (not wired in the app yet).
            AppNavDestination(
              icon: Icons.chat_bubble_outline,
              selectedIcon: Icons.chat_bubble,
              label: loc.navMessages,
              badgeCount: 2,
            ),
            AppNavDestination(
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              label: loc.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedDemo extends StatefulWidget {
  const _SegmentedDemo();

  @override
  State<_SegmentedDemo> createState() => _SegmentedDemoState();
}

class _SegmentedDemoState extends State<_SegmentedDemo> {
  bool _driver = false;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return SegmentedControl<bool>(
      segments: [
        Segment(value: false, label: loc.rolePassenger),
        Segment(value: true, label: loc.roleDriver),
      ],
      selected: _driver,
      onChanged: (v) => setState(() => _driver = v),
    );
  }
}

// l10n-ignore-end
