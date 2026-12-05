import 'dart:math' as math;

/// Prices in TND as cost sharing: a suggestion from the
/// distance, an allowed range around it, steps of 0.5 TND.
///
/// The rates are here until they move to a server table (`app_config`)
/// that can change without an app update. Example
/// assumptions: fuel ≈ 2.5 TND/L, 6.5 L/100 km, wear included → ≈ 0.19
/// TND/km per car, shared by 4 → 0.05 TND/km per seat.
abstract final class Pricing {
  /// TND per seat and road kilometre.
  static const ratePerKm = 0.05;

  /// Road distance ≈ straight line × this (Tunis–Sousse: 115 km → 144 km).
  static const roadFactor = 1.25;

  /// The lowest suggestion and the lowest price.
  static const minSuggestion = 2.0;
  static const minPrice = 1.0;

  /// No seat costs more than this, whatever the distance.
  static const hardMax = 100.0;

  static const step = 0.5;

  /// Rounds to the nearest 0.5 TND.
  static double roundToStep(double x) => (x / step).round() * step;

  /// Road kilometres for a straight-line distance.
  static double roadKm(double crowKm) => crowKm * roadFactor;

  /// The suggested price per seat for [crowKm] km as the crow flies.
  static double suggested(double crowKm) => math.min(
    hardMax,
    math.max(minSuggestion, roundToStep(roadKm(crowKm) * ratePerKm)),
  );

  /// The allowed prices: 50 % to 150 % of the suggestion, in steps of 0.5.
  static (double, double) range(double suggestion) => (
    math.max(minPrice, roundToStep(suggestion * 0.5)),
    math.min(hardMax, roundToStep(suggestion * 1.5)),
  );
}
