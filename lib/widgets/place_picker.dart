import 'package:flutter/material.dart';

import '../data/localities.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';

/// A town's or governorate's name in the app's language; [fallback] (the
/// text stored with an old ride) when the id is unknown or the localities
/// aren't loaded.
String placeName(BuildContext context, String? id, String fallback) =>
    Localities.instance?.nameOf(
      id,
      Localizations.localeOf(context).languageCode,
    ) ??
    fallback;

/// The picker's answer: a town or a governorate, or [PlacePick.any] for
/// "any town".
class PlacePick {
  const PlacePick(this.id, {this.isGovernorate = false});
  const PlacePick.any() : id = null, isGovernorate = false;

  final String? id;
  final bool isGovernorate;
}

/// Opens the town picker: a search box over the ~260 towns and the 24
/// governorates, accent- and Arabic-insensitive; the main towns while the
/// box is empty.
Future<PlacePick?> showPlacePicker(
  BuildContext context, {
  required String title,
  String? selectedId,
  bool townsOnly = false,
}) => showAppBottomSheet<PlacePick>(
  context: context,
  title: title,
  builder: (_) => PlacePicker(selectedId: selectedId, townsOnly: townsOnly),
);

class PlacePicker extends StatefulWidget {
  const PlacePicker({super.key, this.selectedId, this.townsOnly = false});

  final String? selectedId;

  /// Publish: a ride leaves from a town, not a governorate, and "any town"
  /// is not an answer.
  final bool townsOnly;

  @override
  State<PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<PlacePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final data = Localities.instance;
    final query = _query.trim();
    final matches = data == null
        ? const <PlaceMatch>[]
        : query.isEmpty
        ? [for (final p in data.popular(16)) PlaceMatch.place(p)]
        : data
              .search(query)
              .where((m) => !widget.townsOnly || !m.isGovernorate)
              .toList();

    Widget row(PlaceMatch? m) {
      final id = m?.id;
      final selected = id == widget.selectedId;
      final String title;
      final String? subtitle;
      if (m == null) {
        title = loc.anyCity;
        subtitle = null;
      } else if (m.isGovernorate) {
        title = loc.placeGovernorate(m.governorate!.name(lang));
        subtitle = loc.placeGovernorateHint;
      } else {
        title = m.place!.name(lang);
        subtitle = data?.governorate(m.place!.gov)?.name(lang);
      }
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: AppListRow(
          key: ValueKey('place_${id ?? 'any'}'),
          icon: m == null
              ? Icons.public
              : m.isGovernorate
              ? Icons.map_outlined
              : Icons.location_city_outlined,
          title: title,
          subtitle: subtitle,
          trailing: selected
              ? Icon(Icons.check, size: AppIconSize.sm, color: c.action)
              : const SizedBox.shrink(),
          onTap: () => Navigator.of(context).pop(
            m == null
                ? const PlacePick.any()
                : PlacePick(m.id, isGovernorate: m.isGovernorate),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSearchField(
          key: const Key('place_search'),
          hint: loc.searchCityHint,
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSpace.s8),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.55,
          ),
          child: matches.isEmpty && query.isNotEmpty
              ? Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    vertical: AppSpace.s24,
                  ),
                  child: Text(
                    loc.placeNoMatch(query),
                    textAlign: TextAlign.center,
                    style: AppType.body.copyWith(color: c.muted),
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    if (query.isEmpty) ...[
                      if (!widget.townsOnly) row(null),
                      _Label(loc.placeMainTowns),
                    ],
                    for (final m in matches) row(m),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(
      AppSpace.s4,
      AppSpace.s16,
      AppSpace.s4,
      AppSpace.s4,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: AppType.caption.copyWith(
          color: context.colors.muted,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
