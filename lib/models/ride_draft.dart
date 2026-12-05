import '../data/localities.dart';

/// A ride being published: what the Publish steps collect.
class RideDraft {
  String? fromId;
  String? toId;
  String meetingPoint = '';

  /// The day (no time) and the time of departure, on the phone's clock.
  DateTime? day;
  int? hour;
  int? minute;

  int seats = 3;
  double? price;

  bool hasAc = false;

  /// 'small', 'medium' or 'large'.
  String luggage = 'medium';
  bool smokingAllowed = false;
  bool petsAllowed = false;
  bool maxTwoBack = false;
  String description = '';

  /// The earliest departure the app accepts: 15 minutes from [now].
  static const minLead = Duration(minutes: 15);

  static const maxSeats = 8;
  static const maxMeetingPoint = 200;
  static const maxDescription = 500;

  /// The departure, once a day and a time are picked.
  DateTime? get departure {
    final d = day, h = hour, m = minute;
    if (d == null || h == null || m == null) return null;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  bool get hasRoute => fromId != null && toId != null;
  bool get sameTown => hasRoute && fromId == toId;

  bool isFuture(DateTime now) {
    final at = departure;
    return at != null && !at.isBefore(now.add(minLead));
  }

  /// The row for `rides` (migration 0005 columns). [data] gives the towns'
  /// French names for the old text columns, which build 1.0.0+1 still
  /// reads; the database derives ride_date, time, price and the seats.
  Map<String, dynamic> toRow(Localities data, String driverId) {
    final from = data.place(fromId)!, to = data.place(toId)!;
    final meeting = meetingPoint.trim();
    final text = description.trim();
    return {
      'driver_id': driverId,
      'departure': from.fr,
      'destination': to.fr,
      'origin_id': from.id,
      'origin_gov': from.gov,
      'destination_id': to.id,
      'destination_gov': to.gov,
      'departure_at': departure!.toUtc().toIso8601String(),
      'price_tnd': price,
      'seats_total': seats,
      'meeting_point': meeting.isEmpty ? null : meeting,
      'has_ac': hasAc,
      'luggage': luggage,
      'smoking_allowed': smokingAllowed,
      'pets_allowed': petsAllowed,
      'max_two_back': maxTwoBack,
      'is_daily': false,
      'description': text.isEmpty ? null : text,
    };
  }
}
