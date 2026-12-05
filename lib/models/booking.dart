class Booking {
  final String id;
  final String rideId;
  final String passengerId;

  /// 'pending', 'accepted', 'rejected', 'cancelled', 'expired' or
  /// 'completed' (migration 0005). Changed only by the booking RPCs.
  final String status;
  final DateTime createdAt;

  /// Seats asked for (1 for every booking made before migration 0005).
  final int seats;

  /// Set when [status] is 'cancelled': 'passenger' or 'driver', and the
  /// reason they gave, if any.
  final String? cancelledBy;
  final String? cancelReason;

  /// A ready-made reason ('schedule_change', 'car_breakdown',
  /// 'other_transport', 'other', 'account_deleted'; migration 0006), shown
  /// in the reader's language; [cancelReason] is then the optional free text.
  final String? cancelReasonCode;

  /// Free seats left on the ride, when the read includes them (the driver's
  /// pending requests): Accept is off when they are fewer than [seats].
  final int? rideSeatsFree;

  bool get rideHasNoRoom => rideSeatsFree != null && rideSeatsFree! < seats;

  // Optionnel : des champs pour l'UI jointe (nom du passager, etc)
  final String? passengerName;

  Booking({
    required this.id,
    required this.rideId,
    required this.passengerId,
    required this.status,
    required this.createdAt,
    this.passengerName,
    this.seats = 1,
    this.cancelledBy,
    this.cancelReason,
    this.cancelReasonCode,
    this.rideSeatsFree,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    // Supabase returns related user data if configured with JOINs
    String? pName;
    if (json['users'] != null && json['users']['full_name'] != null) {
      pName = json['users']['full_name'] as String;
    }

    return Booking(
      id: json['id'] as String,
      rideId: json['ride_id'] as String,
      passengerId: json['passenger_id'] as String,
      status: json['status'] as String,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      passengerName: pName,
      seats: json['seats'] as int? ?? 1,
      cancelledBy: json['cancelled_by'] as String?,
      cancelReason: json['cancel_reason'] as String?,
      cancelReasonCode: json['cancel_reason_code'] as String?,
      rideSeatsFree: json['ride_seats_free'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {'ride_id': rideId, 'passenger_id': passengerId, 'status': status};
  }
}
