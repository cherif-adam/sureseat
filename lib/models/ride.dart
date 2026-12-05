import 'package:flutter/material.dart';

/// A ride, as read from `rides_public` (or `rides` for embedded reads).
///
/// The fields from migration 0005 ([departureAt], [status], [seatsTotal],
/// [priceTnd]) are null when a read does not include them; the text columns
/// ([time], [rideDate], [price]) stay until the contract migration.
class Ride {
  final String id;
  final String driverId;
  final String driverName;
  final String driverInitials;
  final String departure;
  final String destination;
  final String time;
  final DateTime rideDate;
  final String price;
  final int availableSeats;
  final double driverRating;
  final Color avatarColor;

  /// The driver's profile photo (rides_public.driver_avatar_url), or null.
  final String? driverAvatarUrl;
  final bool isDaily;
  final String? description;
  final DateTime createdAt;

  /// The real departure instant (the database derives it from [rideDate]
  /// and [time] for rides written the old way).
  final DateTime? departureAt;

  /// 'scheduled', 'cancelled' or 'completed'. "Full" is [isFull].
  final String status;
  final int? seatsTotal;
  final num? priceTnd;

  /// Locality ids (`tn-<gov>-<town>`) and governorate ids (`tn-<gov>`),
  /// set by the database for every ride (migration 0005).
  final String? originId;
  final String? destinationId;
  final String? originGov;
  final String? destinationGov;

  /// Where the driver picks passengers up, in the driver's words.
  final String? meetingPoint;

  /// Preferences; null when the driver didn't say.
  final bool? hasAc;

  /// 'small', 'medium' or 'large'.
  final String? luggage;
  final bool? smokingAllowed;
  final bool? petsAllowed;
  final bool? maxTwoBack;
  final String? cancelReason;

  /// The driver's ready-made reason (migration 0006, see
  /// `Booking.cancelReasonCode`); [cancelReason] is then optional free text.
  final String? cancelReasonCode;

  /// The trip's estimated duration in minutes, when known.
  final int? estDurationMin;

  const Ride({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.driverInitials,
    required this.departure,
    required this.destination,
    required this.time,
    required this.rideDate,
    required this.price,
    required this.availableSeats,
    required this.driverRating,
    required this.avatarColor,
    this.driverAvatarUrl,
    this.isDaily = false,
    this.description,
    required this.createdAt,
    this.departureAt,
    this.status = 'scheduled',
    this.seatsTotal,
    this.priceTnd,
    this.originId,
    this.destinationId,
    this.originGov,
    this.destinationGov,
    this.meetingPoint,
    this.hasAc,
    this.luggage,
    this.smokingAllowed,
    this.petsAllowed,
    this.maxTwoBack,
    this.cancelReason,
    this.cancelReasonCode,
    this.estDurationMin,
  });

  /// The departure in the phone's time zone: [departureAt] when the read
  /// has it, otherwise [rideDate] and the text [time].
  DateTime get localDeparture {
    final at = departureAt;
    if (at != null) return at.toLocal();
    final parts = time.split(':');
    return DateTime(
      rideDate.year,
      rideDate.month,
      rideDate.day,
      int.tryParse(parts.first) ?? 0,
      parts.length > 1
          ? int.tryParse(
                  parts[1].length > 2 ? parts[1].substring(0, 2) : parts[1],
                ) ??
                0
          : 0,
    );
  }

  /// The price per seat: [priceTnd], or the amount in the text [price].
  num? get seatPrice => priceTnd ?? _amount(price);

  static num? _amount(String text) {
    final m = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(text);
    return m == null ? null : num.tryParse(m.group(0)!.replaceAll(',', '.'));
  }

  /// Whether the driver said anything about the trip's conditions.
  bool get hasPreferences =>
      hasAc != null ||
      luggage != null ||
      smokingAllowed != null ||
      petsAllowed != null ||
      maxTwoBack != null;

  bool get isFull => availableSeats <= 0;

  /// The driver deleted their account (migration 0006): the ride stays for
  /// its passengers' history, with no driver id or name.
  bool get driverDeleted => driverId.isEmpty;
  bool get isCancelled => status == 'cancelled';
  bool get isCompleted => status == 'completed';

  /// Completed, or past its estimated arrival (6 h when unknown, as the
  /// server's lifecycle job assumes) while the job hasn't marked it yet:
  /// both read "Ride completed" everywhere.
  bool get isDone =>
      isCompleted ||
      (status == 'scheduled' &&
          DateTime.now().isAfter(
            localDeparture.add(Duration(minutes: estDurationMin ?? 360)),
          ));

  factory Ride.fromJson(Map<String, dynamic> json) {
    return Ride(
      id: json['id'] as String,
      driverId: json['driver_id'] as String? ?? '',
      // null once the driver deleted their account (migration 0006)
      driverName: json['driver_name'] as String? ?? '',
      driverInitials: json['driver_initials'] as String? ?? '??',
      departure: json['departure'] as String,
      destination: json['destination'] as String,
      time: json['time'] as String,
      rideDate: json['ride_date'] != null
          ? DateTime.parse(json['ride_date'] as String)
          : DateTime.now(),
      price: json['price'] as String,
      availableSeats: json['available_seats'] as int,
      driverRating: (json['driver_rating'] as num?)?.toDouble() ?? 5.0,
      avatarColor: json['avatar_color'] != null
          ? Color(int.parse(json['avatar_color'] as String))
          : const Color(0xFF1565C0),
      driverAvatarUrl: json['driver_avatar_url'] as String?,
      isDaily: json['is_daily'] as bool? ?? false,
      description: json['description'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : DateTime.now(),
      departureAt: json['departure_at'] != null
          ? DateTime.parse(json['departure_at'] as String)
          : null,
      status: json['status'] as String? ?? 'scheduled',
      seatsTotal: json['seats_total'] as int?,
      priceTnd: json['price_tnd'] as num?,
      originId: json['origin_id'] as String?,
      destinationId: json['destination_id'] as String?,
      originGov: json['origin_gov'] as String?,
      destinationGov: json['destination_gov'] as String?,
      meetingPoint: json['meeting_point'] as String?,
      hasAc: json['has_ac'] as bool?,
      luggage: json['luggage'] as String?,
      smokingAllowed: json['smoking_allowed'] as bool?,
      petsAllowed: json['pets_allowed'] as bool?,
      maxTwoBack: json['max_two_back'] as bool?,
      cancelReason: json['cancel_reason'] as String?,
      cancelReasonCode: json['cancel_reason_code'] as String?,
      estDurationMin: json['est_duration_min'] as int?,
    );
  }
}
