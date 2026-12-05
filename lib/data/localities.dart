import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../core/logger.dart';
import '../core/pricing.dart';

/// Tunisian localities: ~260 towns and the 24
/// governorates, in French, Arabic and English, from
/// `assets/data/tn_localities.json` (GeoNames, CC BY 4.0, built by
/// `tool/build_localities.py`).
///
/// Ids are the ones rides store: `tn-<gov>` for a governorate,
/// `tn-<gov>-<town>` for a town.
class Place {
  const Place({
    required this.id,
    required this.gov,
    required this.fr,
    required this.ar,
    this.en,
    this.aliases = const [],
    required this.lat,
    required this.lng,
    required this.rank,
  });

  final String id;

  /// The governorate's id, `tn-<gov>`.
  final String gov;
  final String fr;
  final String ar;
  final String? en;
  final List<String> aliases;
  final double lat;
  final double lng;

  /// 1 for the most populated town.
  final int rank;

  /// The name in [languageCode] ('fr', 'en' or 'ar').
  String name(String languageCode) => switch (languageCode) {
    'ar' => ar,
    'en' => en ?? fr,
    _ => fr,
  };

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: j['id'] as String,
    gov: j['gov'] as String,
    fr: j['fr'] as String,
    ar: j['ar'] as String,
    en: j['en'] as String?,
    aliases: [for (final a in (j['aka'] as List? ?? const [])) a as String],
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    rank: j['rank'] as int,
  );
}

class Governorate {
  const Governorate({
    required this.id,
    required this.fr,
    required this.ar,
    this.en,
    required this.capital,
  });

  final String id;
  final String fr;
  final String ar;
  final String? en;

  /// The capital's place id.
  final String capital;

  String name(String languageCode) => switch (languageCode) {
    'ar' => ar,
    'en' => en ?? fr,
    _ => fr,
  };

  factory Governorate.fromJson(Map<String, dynamic> j) => Governorate(
    id: j['id'] as String,
    fr: j['fr'] as String,
    ar: j['ar'] as String,
    en: j['en'] as String?,
    capital: j['capital'] as String,
  );
}

/// A search answer: a town, or a whole governorate.
class PlaceMatch {
  const PlaceMatch.place(Place this.place) : governorate = null;
  const PlaceMatch.governorate(Governorate this.governorate) : place = null;

  final Place? place;
  final Governorate? governorate;

  String get id => place?.id ?? governorate!.id;
  bool get isGovernorate => governorate != null;
}

class Localities {
  Localities._(this.places, this.governorates)
    : _byId = {for (final p in places) p.id: p},
      _govById = {for (final g in governorates) g.id: g},
      _keys = {
        for (final p in places)
          p.id: {
            for (final n in [p.fr, p.ar, p.en ?? p.fr, ...p.aliases])
              normalizePlaceName(n),
          }.toList(),
      },
      _govKeys = {
        for (final g in governorates)
          g.id: {
            for (final n in [g.fr, g.ar, g.en ?? g.fr]) normalizePlaceName(n),
          }.toList(),
      };

  /// Every town, most populated first.
  final List<Place> places;
  final List<Governorate> governorates;
  final Map<String, Place> _byId;
  final Map<String, Governorate> _govById;
  final Map<String, List<String>> _keys;
  final Map<String, List<String>> _govKeys;

  static const asset = 'assets/data/tn_localities.json';

  static Localities? _instance;

  /// The loaded data, or null before [load] (names then fall back to the
  /// text stored with the ride).
  static Localities? get instance => _instance;

  /// Reads the asset once; later calls return the same data.
  static Future<Localities?> load({AssetBundle? bundle}) async {
    if (_instance != null) return _instance;
    try {
      final text = await (bundle ?? rootBundle).loadString(asset);
      _instance = Localities.fromJson(text);
    } catch (e, st) {
      Log.error('Load localities', e, st);
    }
    return _instance;
  }

  factory Localities.fromJson(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final places = [
      for (final p in j['places'] as List)
        Place.fromJson(p as Map<String, dynamic>),
    ]..sort((a, b) => a.rank.compareTo(b.rank));
    final govs = [
      for (final g in j['govs'] as List)
        Governorate.fromJson(g as Map<String, dynamic>),
    ];
    return Localities._(places, govs);
  }

  Place? place(String? id) => id == null ? null : _byId[id];
  Governorate? governorate(String? id) => id == null ? null : _govById[id];

  /// A town's or a governorate's name in [languageCode], or null for an
  /// unknown id.
  String? nameOf(String? id, String languageCode) =>
      place(id)?.name(languageCode) ?? governorate(id)?.name(languageCode);

  /// The [count] most populated towns.
  List<Place> popular([int count = 12]) => places.take(count).toList();

  /// Towns and governorates matching [query], best first: accents, case,
  /// Arabic letter variants and "el/al/ال" are ignored ([normalizePlaceName]).
  /// A governorate comes before its towns when its name matches.
  List<PlaceMatch> search(String query, {int limit = 40}) {
    final q = normalizePlaceName(query);
    if (q.isEmpty) return const [];
    final scored = <(int, int, PlaceMatch)>[];
    for (final g in governorates) {
      final s = _score(_govKeys[g.id]!, q);
      // Ranked with the best town matches (0 = whole name).
      if (s != null) scored.add((s, 0, PlaceMatch.governorate(g)));
    }
    for (final p in places) {
      final s = _score(_keys[p.id]!, q);
      if (s != null) scored.add((s, p.rank, PlaceMatch.place(p)));
    }
    scored.sort((a, b) {
      final byScore = a.$1.compareTo(b.$1);
      return byScore != 0 ? byScore : a.$2.compareTo(b.$2);
    });
    return [for (final s in scored.take(limit)) s.$3];
  }

  /// 0 exact, 1 starts the name, 2 starts a word, 3 inside; null: no match.
  static int? _score(List<String> keys, String q) {
    int? best;
    for (final k in keys) {
      final int? s;
      if (k == q) {
        s = 0;
      } else if (k.startsWith(q)) {
        s = 1;
      } else if (k.contains(' $q')) {
        s = 2;
      } else if (q.length >= 3 && k.contains(q)) {
        s = 3;
      } else {
        s = null;
      }
      if (s != null && (best == null || s < best)) best = s;
    }
    return best;
  }

  /// Kilometres between two towns, as the crow flies (computed here, no
  /// network call); null if either is unknown.
  double? distanceKm(String? fromId, String? toId) {
    final a = place(fromId), b = place(toId);
    if (a == null || b == null) return null;
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(a.lat)) *
            math.cos(rad(b.lat)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  /// The estimated road kilometres between two towns, the distance the
  /// price suggestion uses (straight line × [Pricing.roadFactor]); shown
  /// as "about X km" on Publish and on a ride's page.
  double? roadKm(String? fromId, String? toId) {
    final crow = distanceKm(fromId, toId);
    return crow == null ? null : Pricing.roadKm(crow);
  }
}

// l10n-ignore-start: letters and articles for matching, never shown
const _latin = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
  'ç': 'c', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'ú': 'u', 'û': 'u',
  'ü': 'u', 'ÿ': 'y', 'œ': 'oe', 'æ': 'ae',
  // Arabic letter variants and the Tunisian ڤ for "g".
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي',
  'ڤ': 'ق', 'ڨ': 'ق', 'ؤ': 'و', 'ئ': 'ي',
};

final _tashkeel = RegExp(
  '[\u0610-\u061A\u064B-\u065F\u0670\u0640'
  '\u200E\u200F\u202A-\u202E\u2066-\u2069]',
);
final _separators = RegExp(r"[\s\-'’`‘.,()/]+");
const _articles = {
  'el',
  'al',
  'le',
  'la',
  'les',
  'l',
  'ech',
  'es',
  'er',
  'ez',
  'ed',
  'et',
};

/// [name] reduced for matching: lower case, no accents, Arabic variants
/// merged (أ/إ/آ → ا, ة → ه, ى → ي), no tashkeel, and articles dropped
/// ("El Kef" = "Kef", "الكاف" = "كاف"). Words are kept apart by one space.
String normalizePlaceName(String name) {
  final lower = name.toLowerCase().replaceAll(_tashkeel, '');
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(_latin[ch] ?? ch);
  }
  final words = <String>[];
  for (var w in b.toString().split(_separators)) {
    if (w.isEmpty || _articles.contains(w)) continue;
    if (w.length > 2 && w.startsWith('ال')) w = w.substring(2);
    // l10n-ignore-end
    words.add(w);
  }
  return words.join(' ');
}
