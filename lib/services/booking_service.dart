import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';
import '../models/booking.dart';
import '../models/ride.dart';

/// Booking requests. Every method throws an [AppException] on failure; the
/// stream reports its errors as [AppException]s too.
class BookingService {
  BookingService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  // Every booking change goes through a database function (migration 0005):
  // it checks who is asking and locks the ride row, so two answers on the
  // last seat can never both win. Refusals arrive as AppException kinds:
  // a full or gone ride → unavailable, a booking that changed meanwhile →
  // conflict, a second active request → duplicate.

  /// The signed-in user asks for [seats] seats on [rideId].
  Future<void> requestBooking(String rideId, {int seats = 1}) =>
      guard('Request booking', () async {
        await _supabase.rpc(
          'request_booking',
          params: {'p_ride_id': rideId, 'p_seats': seats},
        );
      });

  /// The driver accepts: the seats are taken on the server, atomically.
  Future<void> acceptBooking(String bookingId) =>
      guard('Accept booking', () async {
        await _supabase.rpc(
          'accept_booking',
          params: {'p_booking_id': bookingId},
        );
      });

  /// The driver refuses a pending request.
  Future<void> rejectBooking(String bookingId) =>
      guard('Reject booking', () async {
        await _supabase.rpc(
          'reject_booking',
          params: {'p_booking_id': bookingId},
        );
      });

  /// The passenger withdraws, or the driver removes a passenger. An accepted
  /// booking gives its seats back. The reason [code] and [text] (≤ 300
  /// characters) are optional.
  Future<void> cancelBooking(String bookingId, {String? code, String? text}) =>
      guard('Cancel booking', () async {
        await _supabase.rpc(
          'cancel_booking',
          params: {
            'p_booking_id': bookingId,
            'p_reason_code': code,
            'p_reason': text,
          },
        );
      });

  // Demandes en attente sur les trajets d'un conducteur, en direct.
  //
  // The stream has no status filter on purpose: with `.eq('status',
  // 'pending')`, a request that becomes accepted or rejected no longer
  // matches the filter, Realtime sends nothing, and the card stayed on screen
  // until the page was reopened. Instead every booking the driver can see
  // (RLS: their own and those on their rides) is streamed, and the pending
  // requests on the driver's rides are kept here, with the passengers' names
  // (2 queries per change instead of 2 per booking).
  Stream<List<Booking>> getPendingBookingsForDriver(String driverId) {
    return guardStream('Pending requests', _pendingBookings(driverId));
  }

  Stream<List<Booking>> _pendingBookings(String driverId) {
    return _supabase
        .from('bookings')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .asyncMap((rows) async {
          final pending = rows.where((r) => r['status'] == 'pending').toList();
          if (pending.isEmpty) return <Booking>[];

          final rideIds = pending
              .map((r) => r['ride_id'] as String)
              .toSet()
              .toList();
          final myRides = await _supabase
              .from('rides')
              .select('id, available_seats')
              .eq('driver_id', driverId)
              .inFilter('id', rideIds);
          final free = {
            for (final r in myRides)
              r['id'] as String: r['available_seats'] as int?,
          };
          final mine = free.keys.toSet();
          final requests = pending
              .where((r) => mine.contains(r['ride_id']))
              .toList();
          if (requests.isEmpty) return <Booking>[];

          final passengerIds = requests
              .map((r) => r['passenger_id'] as String)
              .toSet()
              .toList();
          final users = await _supabase
              .from('users')
              .select('id, full_name')
              .inFilter('id', passengerIds);
          final names = {
            for (final u in users) u['id'] as String: u['full_name'],
          };
          return requests
              .map(
                (r) => Booking.fromJson({
                  ...r,
                  'users': {'full_name': names[r['passenger_id']]},
                  'ride_seats_free': free[r['ride_id']],
                }),
              )
              .toList();
        });
  }

  /// How many booking requests [passengerId] has made, whatever their
  /// status.
  Future<int> countBookings(String passengerId) =>
      guard('Count bookings', () async {
        return await _supabase
            .from('bookings')
            .count()
            .eq('passenger_id', passengerId);
      });

  /// Every booking on the driver's [rideId], newest first, with the
  /// passengers' names (2 queries).
  Future<List<Booking>> getRideBookings(String rideId) =>
      guard('Load ride bookings', () async {
        final rows = await _supabase
            .from('bookings')
            .select()
            .eq('ride_id', rideId)
            .order('created_at', ascending: false);
        final names = await _names(
          rows.map((r) => r['passenger_id'] as String).toSet().toList(),
        );
        return [
          for (final r in rows)
            Booking.fromJson({
              ...r,
              'users': {'full_name': names[r['passenger_id']]},
            }),
        ];
      });

  /// Pending requests per ride, for the driver's cards.
  Future<Map<String, int>> pendingCounts(List<String> rideIds) =>
      guard('Count pending requests', () async {
        if (rideIds.isEmpty) return <String, int>{};
        final rows = await _supabase
            .from('bookings')
            .select('ride_id')
            .eq('status', 'pending')
            .inFilter('ride_id', rideIds);
        final counts = <String, int>{};
        for (final r in rows) {
          final id = r['ride_id'] as String;
          counts[id] = (counts[id] ?? 0) + 1;
        }
        return counts;
      });

  /// The passenger's bookings, newest first, each with its ride as
  /// `rides_public` shows it (driver name from the profile, towns, status);
  /// the ride is null if the passenger can no longer see it.
  Future<List<({Booking booking, Ride? ride})>> getPassengerTrips(
    String passengerId,
  ) => guard('Load my trips', () async {
    final rows = await _supabase
        .from('bookings')
        .select()
        .eq('passenger_id', passengerId)
        .order('created_at', ascending: false);
    final rideIds = rows.map((r) => r['ride_id'] as String).toSet().toList();
    final rides = rideIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await _supabase.from('rides_public').select().inFilter('id', rideIds);
    final byId = {for (final r in rides) r['id'] as String: Ride.fromJson(r)};
    return [
      for (final r in rows)
        (booking: Booking.fromJson(r), ride: byId[r['ride_id']]),
    ];
  });

  Future<Map<String, String?>> _names(List<String> userIds) async {
    if (userIds.isEmpty) return const {};
    final users = await _supabase
        .from('users')
        .select('id, full_name')
        .inFilter('id', userIds);
    return {
      for (final u in users) u['id'] as String: u['full_name'] as String?,
    };
  }
}
