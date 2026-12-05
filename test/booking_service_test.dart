// The booking services call the database functions of migration 0005 (never
// a direct table write), and their refusals reach screens as AppException
// kinds. The functions themselves are proven against the real backend by
// tool/rls_check.dart.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/core/app_error.dart';
import 'package:sure_seat/models/ride_query.dart';
import 'package:sure_seat/services/booking_service.dart';
import 'package:sure_seat/services/ride_service.dart';

void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) reply;
  // postgrest reads the request back from the response.
  http.Response json(http.Request request, Object body, int status) =>
      http.Response(
        jsonEncode(body),
        status,
        request: request,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  SupabaseClient client() => SupabaseClient(
    'https://fake.supabase.co',
    'fake-key',
    httpClient: MockClient((request) async {
      sent.add(request);
      return reply(request);
    }),
  );

  setUp(() {
    sent = [];
    reply = (request) => json(request, <String, dynamic>{}, 200);
  });

  test('each booking action is one call to its database function', () async {
    final bookings = BookingService(client: client());
    final rides = RideService(client: client());
    await bookings.requestBooking('r1', seats: 2);
    await bookings.acceptBooking('b1');
    await bookings.rejectBooking('b2');
    await bookings.cancelBooking('b3', code: 'schedule_change');
    await rides.cancelRide('r1', 'other', text: 'Road closed');

    expect(sent.map((r) => '${r.method} ${r.url.path}'), [
      'POST /rest/v1/rpc/request_booking',
      'POST /rest/v1/rpc/accept_booking',
      'POST /rest/v1/rpc/reject_booking',
      'POST /rest/v1/rpc/cancel_booking',
      'POST /rest/v1/rpc/cancel_ride',
    ]);
    expect(sent.map((r) => jsonDecode(r.body)), [
      {'p_ride_id': 'r1', 'p_seats': 2},
      {'p_booking_id': 'b1'},
      {'p_booking_id': 'b2'},
      {
        'p_booking_id': 'b3',
        'p_reason_code': 'schedule_change',
        'p_reason': null,
      },
      {'p_ride_id': 'r1', 'p_reason_code': 'other', 'p_reason': 'Road closed'},
    ]);
  });

  test('refusals from the functions become AppException kinds', () async {
    final bookings = BookingService(client: client());
    Future<AppErrorKind?> kindFor(String code) async {
      reply = (request) => json(request, {
        'code': code,
        'message': 'refused',
        'details': null,
      }, 400);
      try {
        await bookings.acceptBooking('b1');
      } on AppException catch (e) {
        return e.kind;
      }
      return null;
    }

    expect(await kindFor('SS001'), AppErrorKind.unavailable); // ride full
    expect(
      await kindFor('SS002'),
      AppErrorKind.unavailable,
    ); // left / cancelled
    expect(await kindFor('SS003'), AppErrorKind.conflict); // no longer pending
    expect(await kindFor('42501'), AppErrorKind.permission); // not the driver
    expect(await kindFor('23505'), AppErrorKind.duplicate); // already asked
  });

  // The filters are server-side. What each one sends; the real
  // backend's answers are checked by tool/rls_check.dart.
  group('search', () {
    Future<Uri> searched(RideQuery query, {RideCursor? after}) async {
      reply = (request) => json(request, <Object>[], 200);
      await RideService(client: client()).searchRides(query, after: after);
      return sent.last.url;
    }

    test('reads only bookable rides: scheduled, future, a free seat', () async {
      final url = await searched(const RideQuery());
      expect(url.path, '/rest/v1/rides_public');
      expect(url.queryParameters['status'], 'eq.scheduled');
      expect(url.queryParameters['available_seats'], 'gt.0');
      expect(url.queryParametersAll['departure_at'], [startsWith('gt.')]);
      expect(
        url.queryParameters['order'],
        'departure_at.asc.nullslast,id.asc.nullslast',
      );
      expect(url.queryParameters['limit'], '${RideService.pageSize}');
      expect(url.queryParameters.containsKey('origin_id'), isFalse);
    });

    test(
      'a town filters by its id, a governorate by its governorate',
      () async {
        var url = await searched(
          const RideQuery(fromId: 'tn-tunis-tunis', toId: 'tn-sousse-sousse'),
        );
        expect(url.queryParameters['origin_id'], 'eq.tn-tunis-tunis');
        expect(url.queryParameters['destination_id'], 'eq.tn-sousse-sousse');

        url = await searched(
          const RideQuery(
            fromId: 'tn-nabeul',
            fromIsGovernorate: true,
            toId: 'tn-sfax',
            toIsGovernorate: true,
          ),
        );
        expect(url.queryParameters['origin_gov'], 'eq.tn-nabeul');
        expect(url.queryParameters['destination_gov'], 'eq.tn-sfax');
        expect(url.queryParameters.containsKey('origin_id'), isFalse);
      },
    );

    test('a day and a part of it become a departure window', () async {
      final day = DateTime(2026, 12, 5);
      final url = await searched(
        RideQuery(day: day, dayPart: DayPart.afternoon),
      );
      final window = url.queryParametersAll['departure_at']!;
      expect(window, hasLength(3)); // future, and the window
      expect(
        window,
        contains('gte.${DateTime(2026, 12, 5, 12).toUtc().toIso8601String()}'),
      );
      expect(
        window,
        contains('lt.${DateTime(2026, 12, 5, 18).toUtc().toIso8601String()}'),
      );

      final whole = (await searched(
        RideQuery(day: day),
      )).queryParametersAll['departure_at']!;
      expect(
        whole,
        contains('lt.${DateTime(2026, 12, 6).toUtc().toIso8601String()}'),
      );
    });

    test('A/C and luggage', () async {
      final url = await searched(
        const RideQuery(acOnly: true, bigLuggage: true),
      );
      expect(url.queryParameters['has_ac'], 'eq.true');
      expect(url.queryParameters['luggage'], 'in.("medium","large")');
    });

    test(
      'the next page starts after the last ride, by departure then id',
      () async {
        final at = DateTime.utc(2026, 12, 5, 7, 30);
        final url = await searched(
          const RideQuery(),
          after: RideCursor(at, 'abc'),
        );
        final t = at.toIso8601String();
        expect(
          url.queryParameters['or'],
          '(departure_at.gt."$t",and(departure_at.eq."$t",id.gt.abc))',
        );
      },
    );

    test('a full page has a next cursor, a short one has none', () async {
      Map<String, dynamic> row(int i) => {
        'id': 'r$i',
        'driver_name': 'D',
        'departure': 'Tunis',
        'destination': 'Sousse',
        'time': '07:30',
        'price': '10 DT',
        'available_seats': 1,
        'departure_at': DateTime.utc(2026, 12, 5, 7, i).toIso8601String(),
      };
      reply = (request) =>
          json(request, [for (var i = 0; i < 3; i++) row(i)], 200);
      final rides = RideService(client: client());
      final full = await rides.searchRides(const RideQuery(), limit: 3);
      expect(full.next?.id, 'r2');
      final short = await rides.searchRides(const RideQuery(), limit: 4);
      expect(short.next, isNull);
    });
  });
}
