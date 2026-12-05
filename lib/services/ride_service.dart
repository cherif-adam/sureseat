import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';
import '../models/ride.dart';
import '../models/ride_query.dart';

/// Rides: search, publish, a driver's own rides. Every method throws an
/// [AppException] on failure; an empty list always means "no rides".
class RideService {
  RideService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Rides per page of search results.
  static const pageSize = 20;

  /// One page of rides that can still be booked and match [query]:
  /// scheduled, not yet left, with a free seat; soonest first, then by id
  /// so that pages never overlap ([after] is the previous page's end).
  /// Read from `rides_public` (migration 0005), where the driver's name
  /// comes from their profile, not from the ride row.
  /// [hideDrivers]: the drivers the user blocked; their rides are
  /// left out (the server refuses a booking on them anyway).
  Future<RidePage> searchRides(
    RideQuery query, {
    RideCursor? after,
    int limit = pageSize,
    Set<String> hideDrivers = const {},
  }) => guard('Search rides', () async {
    var q = _supabase
        .from('rides_public')
        .select()
        .eq('status', 'scheduled')
        .gt('available_seats', 0)
        .gt('departure_at', DateTime.now().toUtc().toIso8601String());
    final from = query.fromId, to = query.toId;
    if (from != null) {
      q = q.eq(query.fromIsGovernorate ? 'origin_gov' : 'origin_id', from);
    }
    if (to != null) {
      q = q.eq(
        query.toIsGovernorate ? 'destination_gov' : 'destination_id',
        to,
      );
    }
    final (start, end) = query.window();
    if (start != null) q = q.gte('departure_at', start.toIso8601String());
    if (end != null) q = q.lt('departure_at', end.toIso8601String());
    if (hideDrivers.isNotEmpty) {
      q = q.not('driver_id', 'in', '(${hideDrivers.join(',')})');
    }
    if (query.acOnly) q = q.eq('has_ac', true);
    if (query.bigLuggage) q = q.inFilter('luggage', ['medium', 'large']);
    if (after != null) {
      final at = after.departureAt.toUtc().toIso8601String();
      q = q.or(
        'departure_at.gt."$at",'
        'and(departure_at.eq."$at",id.gt.${after.id})',
      );
    }
    final data = await q
        .order('departure_at', ascending: true)
        .order('id', ascending: true)
        .limit(limit);
    final rides = data.map(Ride.fromJson).toList();
    final last = rides.isEmpty ? null : rides.last;
    return RidePage(
      rides,
      rides.length < limit || last?.departureAt == null
          ? null
          : RideCursor(last!.departureAt!, last.id),
    );
  });

  /// One ride by id, whatever its status (null if it is gone or hidden).
  Future<Ride?> getRide(String rideId) => guard('Load ride', () async {
    final row = await _supabase
        .from('rides_public')
        .select()
        .eq('id', rideId)
        .maybeSingle();
    return row == null ? null : Ride.fromJson(row);
  });

  /// Publishes [row] (RideDraft.toRow); returns the new ride's id. The
  /// database sets the free seats, the status and the old text columns.
  Future<String> publishRide(Map<String, dynamic> row) =>
      guard('Publish ride', () async {
        final created = await _supabase
            .from('rides')
            .insert(row)
            .select('id')
            .single();
        return created['id'] as String;
      });

  /// Rides published by [userId], cancelled and completed ones included,
  /// newest first.
  Future<List<Ride>> getUserPublishedRides(String userId) =>
      guard('Load published rides', () async {
        final data = await _supabase
            .from('rides_public')
            .select()
            .eq('driver_id', userId)
            .order('created_at', ascending: false);
        return data.map(Ride.fromJson).toList();
      });

  /// The driver cancels [rideId] with a reason [code] (required) and
  /// optional [text] (≤ 300 characters; required for 'other'). Its pending
  /// and accepted bookings are cancelled too; nothing is deleted.
  Future<void> cancelRide(String rideId, String code, {String? text}) => guard(
    'Cancel ride',
    () async {
      await _supabase.rpc(
        'cancel_ride',
        params: {'p_ride_id': rideId, 'p_reason_code': code, 'p_reason': text},
      );
    },
  );

  /// How many rides [userId] has published, past ones included.
  Future<int> countPublishedRides(String userId) =>
      guard('Count published rides', () async {
        return await _supabase.from('rides').count().eq('driver_id', userId);
      });
}
