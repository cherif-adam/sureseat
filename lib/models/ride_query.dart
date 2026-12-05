import 'ride.dart';

/// A part of the day, for the time filter (Tunisian time, the phone's).
enum DayPart {
  /// Before noon.
  morning(0, 12),
  afternoon(12, 18),
  evening(18, 24);

  const DayPart(this.fromHour, this.toHour);
  final int fromHour;
  final int toHour;
}

/// What Search asks the server for. Every field narrows the
/// results; the server always leaves out rides that are cancelled,
/// completed, full or already gone.
class RideQuery {
  const RideQuery({
    this.fromId,
    this.toId,
    this.fromIsGovernorate = false,
    this.toIsGovernorate = false,
    this.day,
    this.dayPart,
    this.acOnly = false,
    this.bigLuggage = false,
  });

  /// A town id (`tn-<gov>-<town>`) or, with [fromIsGovernorate], a
  /// governorate id (`tn-<gov>`): every town in it matches.
  final String? fromId;
  final String? toId;
  final bool fromIsGovernorate;
  final bool toIsGovernorate;

  /// A calendar day on the phone; null for any day.
  final DateTime? day;

  /// Only with [day]: the part of that day.
  final DayPart? dayPart;

  /// Air conditioning.
  final bool acOnly;

  /// Room for a medium or large bag.
  final bool bigLuggage;

  /// How many filters of the sheet are on (not the route or the day).
  int get filterCount =>
      (dayPart != null && day != null ? 1 : 0) +
      (acOnly ? 1 : 0) +
      (bigLuggage ? 1 : 0);

  bool get isNarrowed =>
      fromId != null || toId != null || day != null || filterCount > 0;

  /// The departure window: [start, end), in UTC; nulls for no bound.
  (DateTime?, DateTime?) window() {
    final d = day;
    if (d == null) return (null, null);
    final part = dayPart;
    final start = DateTime(d.year, d.month, d.day, part?.fromHour ?? 0);
    final end = part == null || part.toHour == 24
        ? DateTime(d.year, d.month, d.day + 1)
        : DateTime(d.year, d.month, d.day, part.toHour);
    return (start.toUtc(), end.toUtc());
  }

  RideQuery copyWith({
    String? Function()? fromId,
    String? Function()? toId,
    bool? fromIsGovernorate,
    bool? toIsGovernorate,
    DateTime? Function()? day,
    DayPart? Function()? dayPart,
    bool? acOnly,
    bool? bigLuggage,
  }) => RideQuery(
    fromId: fromId == null ? this.fromId : fromId(),
    toId: toId == null ? this.toId : toId(),
    fromIsGovernorate: fromIsGovernorate ?? this.fromIsGovernorate,
    toIsGovernorate: toIsGovernorate ?? this.toIsGovernorate,
    day: day == null ? this.day : day(),
    dayPart: dayPart == null ? this.dayPart : dayPart(),
    acOnly: acOnly ?? this.acOnly,
    bigLuggage: bigLuggage ?? this.bigLuggage,
  );
}

/// Where the next page starts: after this ride, in (departure, id) order.
class RideCursor {
  const RideCursor(this.departureAt, this.id);
  final DateTime departureAt;
  final String id;
}

/// One page of results; [next] is null on the last page.
class RidePage {
  const RidePage(this.rides, this.next);
  final List<Ride> rides;
  final RideCursor? next;
}
