// A stand-in for the Supabase backend in widget tests: screens build their
// services from Supabase.instance, so [initFakeSupabase] initializes it with
// an in-memory HTTP client that answers PostgREST reads from [FakeData].
// Realtime is not faked: screens that subscribe get no live updates.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sure_seat/data/localities.dart';

const meId = '00000000-0000-4000-8000-000000000001';
const driverId = '00000000-0000-4000-8000-000000000002';
const passengerId = '00000000-0000-4000-8000-000000000003';

/// Sample rows, with long names to stress narrow layouts. Latin on purpose:
/// city and person names are data, not translated.
class FakeData {
  static final today = DateTime.now();
  static String day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static const meName = 'Mohamed Amine Ben Salah';
  static const driverName = 'Abdelkader Ben Youssef';
  static const passengerName = 'Aïcha Trabelsi Ben Ammar';
  static const email = 'mohamed.amine@example.com';

  static Map<String, dynamic> ride(
    String id, {
    required String driver,
    required String driverName,
    required String from,
    required String to,
    required int seats,
    required String price,
    bool daily = false,
    String time = '07:30',
    int inDays = 3,
    bool? ac,
    String? luggage,
    String? meetingPoint,
  }) => {
    'id': id,
    'driver_id': driver,
    'driver_name': driverName,
    'driver_initials': driverName[0],
    'departure': from,
    'destination': to,
    'time': time,
    'ride_date': day(today.add(Duration(days: inDays))),
    'price': price,
    'available_seats': seats,
    'driver_rating': 5.0,
    'avatar_color': '4278190080',
    'is_daily': daily,
    'description': null,
    'created_at': today.toIso8601String(),
    // Migration 0005 columns (rides_public).
    'status': 'scheduled',
    'departure_at': _at(inDays, time).toUtc().toIso8601String(),
    'seats_total': seats,
    'price_tnd': num.tryParse(price.split(' ').first),
    'origin_id': cityId(from),
    'destination_id': cityId(to),
    'origin_gov': govOf(cityId(from)),
    'destination_gov': govOf(cityId(to)),
    'has_ac': ac,
    'luggage': luggage,
    'meeting_point': meetingPoint,
  };

  static DateTime _at(int inDays, String time) {
    final d = today.add(Duration(days: inDays));
    final hm = time.split(':').map(int.parse).toList();
    return DateTime(d.year, d.month, d.day, hm[0], hm[1]);
  }

  /// The locality id migration 0005 gives an old ride's city.
  static String cityId(String city) {
    final slug = switch (city) {
      'La Manouba' => 'manouba',
      'Le Kef' => 'kef',
      'Gabès' => 'gabes',
      'Béja' => 'beja',
      _ => city.toLowerCase().replaceAll(' ', '-'),
    };
    return 'tn-$slug-$slug';
  }

  /// 'tn-ben-arous' for 'tn-ben-arous-ben-arous' (a capital's id).
  static String govOf(String placeId) =>
      'tn-${placeId.substring(3, 3 + (placeId.length - 4) ~/ 2)}';

  static final rideOther = ride(
    'r1',
    driver: driverId,
    driverName: driverName,
    from: 'Ben Arous',
    to: 'Sidi Bouzid',
    seats: 3,
    price: '12 DT',
    daily: true,
  );

  /// Full: its 3 seats are taken.
  static final rideMine = {
    ...ride(
      'r2',
      driver: meId,
      driverName: meName,
      from: 'La Manouba',
      to: 'Tataouine',
      seats: 0,
      price: '7 DT',
    ),
    'seats_total': 3,
  };

  /// Someone else's ride, cancelled by its driver: my booking on it
  /// shows who cancelled and why.
  static final rideCancelled = {
    ...ride(
      'r3',
      driver: driverId,
      driverName: driverName,
      from: 'Sousse',
      to: 'Tunis',
      seats: 2,
      price: '8 DT',
      inDays: 2,
    ),
    'status': 'cancelled',
    'cancel_reason_code': 'car_breakdown',
  };

  /// My ride that left yesterday (a past ride on the driver side).
  static final rideDeparted = ride(
    'r4',
    driver: meId,
    driverName: meName,
    from: 'Tunis',
    to: 'Nabeul',
    seats: 2,
    price: '6 DT',
    inDays: -1,
  );

  /// How the French screen shows the code 'car_breakdown' (migration
  /// 0006): a code, so the Arabic and English screens translate it.
  static const cancelReason = 'Voiture en panne';

  /// What the app wrote: inserts (table name, row) and database function
  /// calls (name, parameters), in order.
  static final writes = <(String, Map<String, dynamic>)>[];

  /// Tables that answer with no rows (empty states).
  static Set<String> emptyTables = {};

  /// Answer with [storeTables] (the Play Store screenshots) instead.
  static bool storeData = false;

  /// Extra rides on Search, for the scrolling benchmark
  /// (perf/search_scroll_test.dart).
  static int extraRides = 0;

  static List<Map<String, dynamic>> _extraRides() {
    const cities = [
      'Tunis',
      'Sousse',
      'Sfax',
      'Bizerte',
      'Nabeul',
      'Monastir',
      'Kairouan',
      'Gabès',
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    return [
      for (var i = 0; i < extraRides; i++)
        ride(
          'x$i',
          driver: driverId,
          driverName: driverName,
          from: cities[i % cities.length],
          to: cities[(i + 3) % cities.length],
          seats: 1 + i % 4,
          price: '${8 + i % 15} DT',
          time: '${two(6 + i % 14)}:${two(i * 7 % 60)}',
          inDays: 1 + i % 5,
          daily: i % 7 == 0,
        ),
    ];
  }

  /// Tables whose requests fail as if the phone were offline.
  static Set<String> offlineTables = {};

  static Map<String, List<Map<String, dynamic>>> tables() => {
    ...(storeData ? storeTables() : _tables()),
    ...overrides,
  };

  /// Tables replaced for one test (reset them in tearDown). Database
  /// functions answer from a table of their name too (`ride_contacts`).
  static Map<String, List<Map<String, dynamic>>> overrides = {};

  /// Database functions answered with this body instead of rows
  /// (`export_my_data` returns one JSON object).
  static Map<String, Object?> rpcAnswers = {};

  /// Database functions that fail: name → (HTTP status, PostgREST error).
  static Map<String, (int, Map<String, dynamic>)> rpcErrors = {};

  /// Signing in with this password fails like a wrong password.
  static const wrongPassword = 'wrong-pass-1';

  /// Sign-ins sent to Supabase Auth (passwords are not kept).
  static int signIns = 0;

  /// The demo visitor's email, as query 21 signs the accounts up
  /// ('demo-' + seed key): the store shots run as the demo account.
  static const demoVisitorEmail = 'demo-visitor@example.com';

  /// French town names of the ids the demo seed uses (as `demo_ride`).
  static const _demoTowns = {
    'tn-tunis-tunis': 'Tunis',
    'tn-sousse-sousse': 'Sousse',
    'tn-sfax-sfax': 'Sfax',
    'tn-nabeul-nabeul': 'Nabeul',
    'tn-bizerte-bizerte': 'Bizerte',
    'tn-monastir-monastir': 'Monastir',
    'tn-medenine-djerba-houmt-souk': 'Djerba - Houmt Souk',
    'tn-kairouan-kairouan': 'Kairouan',
    'tn-mahdia-mahdia': 'Mahdia',
    'tn-gabes-gabes': 'Gabès',
    'tn-nabeul-hammamet': 'Hammamet',
  };

  /// One ride as `private.demo_ride` (migration 0009) writes it: A/C, no
  /// smoking, no pets, at most two in the back; [taken] seats accepted.
  static Map<String, dynamic> _demoRide(
    String id,
    String driver,
    String driverName,
    String from,
    String to,
    int day,
    String at,
    num price,
    int seats,
    int minutes,
    String luggage,
    String? meeting, {
    int taken = 0,
  }) {
    final d = today.add(Duration(days: day));
    final hm = at.split(':').map(int.parse).toList();
    final departure = DateTime(d.year, d.month, d.day, hm[0], hm[1]);
    final priceText =
        '${price == price.roundToDouble() ? price.round() : price} DT';
    final gov = RegExp(r'^tn-[a-z]+');
    return {
      'id': id,
      'driver_id': driver,
      'driver_name': driverName,
      'driver_initials': driverName[0],
      'departure': _demoTowns[from],
      'destination': _demoTowns[to],
      'time': at,
      'ride_date': FakeData.day(d),
      'price': priceText,
      'available_seats': seats - taken,
      'driver_rating': 5.0,
      'avatar_color': '4278190080',
      'is_daily': false,
      'description': null,
      'created_at': today.toIso8601String(),
      'status': 'scheduled',
      'departure_at': departure.toUtc().toIso8601String(),
      'seats_total': seats,
      'price_tnd': price,
      'origin_id': from,
      'destination_id': to,
      'origin_gov': gov.stringMatch(from),
      'destination_gov': gov.stringMatch(to),
      'est_duration_min': minutes,
      'has_ac': true,
      'luggage': luggage,
      'smoking_allowed': false,
      'pets_allowed': false,
      'max_two_back': true,
      'meeting_point': meeting,
    };
  }

  /// The store screenshots' data: the demo world exactly as the demo
  /// visitor sees it after `private.reset_demo()` (migration 0010, people
  /// from query 21). Nothing else: no real account, no phone number (demo
  /// accounts have none), no photo (Storage refuses demo uploads).
  static Map<String, List<Map<String, dynamic>>> storeTables() {
    const nour = 'Nour (demo)',
        sami = 'Sami B. (demo)',
        leila = 'Leila M. (demo)',
        mehdi = 'Mehdi K. (demo)',
        rania = 'Rania T. (demo)',
        youssef = 'Youssef A. (demo)',
        amira = 'Amira H. (demo)',
        karim = 'Karim S. (demo)';
    const d1 = driverId,
        d2 = '00000000-0000-4000-8000-000000000012',
        d3 = '00000000-0000-4000-8000-000000000013',
        d4 = '00000000-0000-4000-8000-000000000014',
        p1 = passengerId,
        p2 = '00000000-0000-4000-8000-000000000022',
        p3 = '00000000-0000-4000-8000-000000000023';
    const tunis = 'tn-tunis-tunis',
        sousse = 'tn-sousse-sousse',
        sfax = 'tn-sfax-sfax',
        nabeul = 'tn-nabeul-nabeul',
        bizerte = 'tn-bizerte-bizerte',
        monastir = 'tn-monastir-monastir',
        djerba = 'tn-medenine-djerba-houmt-souk',
        kairouan = 'tn-kairouan-kairouan',
        mahdia = 'tn-mahdia-mahdia',
        gabes = 'tn-gabes-gabes',
        hammamet = 'tn-nabeul-hammamet';
    // reset_demo(): 18 rides by the four drivers, then the visitor's two.
    final r1 = _demoRide(
      'd01',
      d1,
      sami,
      tunis,
      sousse,
      1,
      '07:30',
      8,
      3,
      120,
      'medium',
      'Station Bab Alioua',
      taken: 2,
    );
    final r2 = _demoRide(
      'd02',
      d2,
      leila,
      tunis,
      sfax,
      1,
      '08:00',
      15,
      3,
      210,
      'large',
      'Place Barcelone',
    );
    final r7 = _demoRide(
      'd07',
      d3,
      mehdi,
      tunis,
      monastir,
      3,
      '07:00',
      9,
      3,
      150,
      'medium',
      'Station Bab Alioua',
    );
    final r8 = _demoRide(
      'd08',
      d4,
      rania,
      tunis,
      djerba,
      3,
      '06:00',
      25,
      3,
      330,
      'large',
      null,
    );
    final r13 = _demoRide(
      'd13',
      d1,
      sami,
      tunis,
      sfax,
      5,
      '07:00',
      15,
      3,
      210,
      'medium',
      null,
    );
    final v1 = _demoRide(
      'v1',
      meId,
      nour,
      tunis,
      sousse,
      2,
      '08:00',
      8,
      3,
      120,
      'medium',
      'Station Bab Alioua',
      taken: 1,
    );
    final v2 = _demoRide(
      'v2',
      meId,
      nour,
      sousse,
      tunis,
      6,
      '18:00',
      8,
      3,
      120,
      'medium',
      null,
    );
    final rides = [
      r1,
      r2,
      _demoRide(
        'd03',
        d3,
        mehdi,
        sousse,
        tunis,
        1,
        '17:30',
        8,
        2,
        120,
        'small',
        'Gare de Sousse',
      ),
      _demoRide(
        'd04',
        d4,
        rania,
        tunis,
        nabeul,
        2,
        '09:00',
        4,
        3,
        75,
        'medium',
        null,
      ),
      _demoRide(
        'd05',
        d1,
        sami,
        tunis,
        bizerte,
        2,
        '18:00',
        3.5,
        3,
        70,
        'small',
        'Bab Saadoun',
      ),
      _demoRide(
        'd06',
        d2,
        leila,
        sfax,
        tunis,
        2,
        '16:00',
        15,
        3,
        210,
        'large',
        null,
      ),
      r7,
      r8,
      _demoRide(
        'd09',
        d1,
        sami,
        sousse,
        tunis,
        3,
        '18:30',
        8,
        3,
        120,
        'medium',
        null,
      ),
      _demoRide(
        'd10',
        d2,
        leila,
        tunis,
        kairouan,
        4,
        '08:30',
        7.5,
        2,
        140,
        'small',
        null,
      ),
      _demoRide(
        'd11',
        d3,
        mehdi,
        tunis,
        sousse,
        4,
        '14:00',
        8,
        4,
        120,
        'medium',
        null,
      ),
      _demoRide(
        'd12',
        d4,
        rania,
        nabeul,
        tunis,
        4,
        '19:00',
        4,
        3,
        75,
        'small',
        null,
      ),
      r13,
      _demoRide(
        'd14',
        d2,
        leila,
        tunis,
        mahdia,
        5,
        '09:30',
        10,
        3,
        170,
        'medium',
        null,
      ),
      _demoRide(
        'd15',
        d3,
        mehdi,
        bizerte,
        tunis,
        5,
        '08:00',
        3.5,
        3,
        70,
        'small',
        null,
      ),
      _demoRide(
        'd16',
        d4,
        rania,
        tunis,
        gabes,
        6,
        '06:30',
        20,
        3,
        300,
        'large',
        null,
      ),
      _demoRide(
        'd17',
        d1,
        sami,
        monastir,
        tunis,
        6,
        '17:00',
        9,
        3,
        150,
        'medium',
        null,
      ),
      _demoRide(
        'd18',
        d3,
        mehdi,
        tunis,
        hammamet,
        7,
        '10:00',
        3.5,
        3,
        60,
        'small',
        null,
      ),
      v1,
      v2,
    ];
    final now = DateTime.now();
    String ago(Duration d) => now.subtract(d).toIso8601String();
    Map<String, dynamic> booking(
      String id,
      Map<String, dynamic> ride,
      String passenger,
      String passengerName,
      String status,
      Duration age, {
      int seats = 1,
      String? cancelledBy,
      String? reason,
    }) => {
      'id': id,
      'ride_id': ride['id'],
      'passenger_id': passenger,
      'status': status,
      'seats': seats,
      'created_at': ago(age),
      'cancelled_by': cancelledBy,
      'cancel_reason_code': reason,
      'rides': ride,
      'users': {'full_name': passengerName},
    };
    Map<String, dynamic> thread(
      String id,
      Map<String, dynamic> ride,
      String passenger,
      String passengerName,
      Duration age,
      List<(String, String, Duration)> messages,
    ) => {
      'id': id,
      'ride_id': ride['id'],
      'passenger_id': passenger,
      'created_at': ago(age),
      'ride': {
        ...ride,
        'driver': {'full_name': ride['driver_name']},
      },
      'passenger': {'full_name': passengerName},
      // Newest first, as the app asks.
      'messages': [
        for (final (sender, text, at) in messages.reversed)
          {'content': text, 'created_at': ago(at), 'sender_id': sender},
      ],
    };
    return {
      'users': [
        {
          'id': meId,
          'full_name': nour,
          'email': demoVisitorEmail,
          'bio': 'Compte de démonstration : tout revient à zéro chaque nuit.',
          'created_at': '2026-11-24T09:00:00Z',
        },
        {
          'id': d1,
          'full_name': sami,
          'bio':
              'Tunis ⇄ Sousse chaque semaine pour le travail. '
              'Ponctuel, musique douce.',
          'vehicle_model': 'Peugeot 208',
          'vehicle_colour': 'Gris',
        },
        {
          'id': d2,
          'full_name': leila,
          'bio': 'Je rentre voir ma famille à Sfax le week-end.',
          'vehicle_model': 'Kia Picanto',
          'vehicle_colour': 'Blanc',
        },
        {
          'id': d3,
          'full_name': mehdi,
          'bio': 'Étudiant à Monastir, trajets réguliers vers Tunis.',
          'vehicle_model': 'Renault Clio',
          'vehicle_colour': 'Bleu',
        },
        {
          'id': d4,
          'full_name': rania,
          'bio': 'Trajets vers le sud, départs tôt le matin.',
          'vehicle_model': 'Volkswagen Polo',
          'vehicle_colour': 'Noir',
        },
        {'id': p1, 'full_name': youssef},
        {'id': p2, 'full_name': amira},
        {'id': p3, 'full_name': karim},
      ],
      'rides': rides,
      'bookings': [
        booking('k1', r1, meId, nour, 'accepted', const Duration(hours: 20)),
        booking('k2', r1, p1, youssef, 'accepted', const Duration(hours: 30)),
        booking('k3', r2, meId, nour, 'pending', const Duration(hours: 3)),
        booking('k4', r7, meId, nour, 'rejected', const Duration(hours: 26)),
        booking(
          'k5',
          r13,
          meId,
          nour,
          'cancelled',
          const Duration(hours: 28),
          cancelledBy: 'passenger',
          reason: 'schedule_change',
        ),
        booking('k6', r8, p2, amira, 'pending', const Duration(hours: 2)),
        booking('k7', v1, p1, youssef, 'pending', const Duration(minutes: 50)),
        booking('k8', v1, p2, amira, 'accepted', const Duration(hours: 9)),
        booking(
          'k9',
          v2,
          p3,
          karim,
          'pending',
          const Duration(hours: 4),
          seats: 2,
        ),
      ],
      'conversations': [
        thread('c1', r1, meId, nour, const Duration(hours: 19), [
          (
            meId,
            'Bonjour ! Je serai à la station Bab Alioua à 7h20.',
            const Duration(hours: 19),
          ),
          (
            d1,
            "Parfait, à demain. Je vous attends devant l'entrée.",
            const Duration(hours: 18),
          ),
        ]),
        thread('c2', r2, meId, nour, const Duration(hours: 3), [
          (
            meId,
            'Bonjour, il reste de la place pour une valise moyenne ?',
            const Duration(hours: 3),
          ),
          (
            d2,
            'Oui, pas de souci. Je confirme ce soir.',
            const Duration(hours: 2),
          ),
        ]),
        thread('c3', v1, p1, youssef, const Duration(minutes: 45), [
          (
            p1,
            'Salam ! Vous passez par Hammam-Lif ? '
                'Je peux vous attendre là-bas.',
            const Duration(minutes: 40),
          ),
        ]),
      ],
      'messages': [],
    };
  }

  static Map<String, List<Map<String, dynamic>>> _tables() => {
    'users': [
      {
        'id': meId,
        'full_name': meName,
        'email': email,
        'created_at': '2026-11-17T09:00:00Z',
      },
      {'id': driverId, 'full_name': driverName},
      {'id': passengerId, 'full_name': passengerName},
    ],
    'rides': [
      rideOther,
      rideMine,
      rideCancelled,
      rideDeparted,
      ..._extraRides(),
    ],
    'bookings': [
      {
        'id': 'b1',
        'ride_id': 'r1',
        'passenger_id': meId,
        'status': 'pending',
        'created_at': today.toIso8601String(),
        'rides': rideOther,
      },
      {
        'id': 'b2',
        'ride_id': 'r2',
        'passenger_id': passengerId,
        'status': 'pending',
        'created_at': today.toIso8601String(),
        'rides': rideMine,
        'users': {'full_name': passengerName},
      },
      {
        'id': 'b3',
        'ride_id': 'r3',
        'passenger_id': meId,
        'status': 'cancelled',
        'cancelled_by': 'driver',
        'cancel_reason_code': 'car_breakdown',
        'created_at': today.subtract(const Duration(days: 1)).toIso8601String(),
      },
    ],
    'conversations': [
      {
        'id': 'c1',
        'ride_id': 'r1',
        'passenger_id': meId,
        'created_at': today.toIso8601String(),
        'ride': {
          ...rideOther,
          'driver': {'full_name': driverName},
        },
        'passenger': {'full_name': meName},
        'messages': [
          {
            'content': 'السلام عليكم، هل ما زال هناك مقعد متاح؟',
            'created_at': today.toIso8601String(),
            'sender_id': meId,
          },
        ],
      },
    ],
    'messages': [],
  };

  /// Every Latin string the sample data can put on screen.
  static const shownData = [
    meName, driverName, passengerName, email,
    'Ben Arous', 'Sidi Bouzid', 'La Manouba', 'Tataouine',
    'Bab Saadoun', // a meeting point, in the driver's words
  ];
}

String _jwt() {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': meId, 'role': 'authenticated', 'exp': 4102444800})}.sig';
}

Session fakeSession({String email = FakeData.email}) =>
    Session.fromJson(_sessionJson(email: email))!;

/// Signs the fake backend in again with another e-mail (store data).
Future<void> setFakeEmail(String email) => Supabase.instance.client.auth
    .setInitialSession(jsonEncode(_sessionJson(email: email)));

Map<String, dynamic> _sessionJson({String email = FakeData.email}) => {
  'access_token': _jwt(),
  'token_type': 'bearer',
  'expires_in': 3600,
  'expires_at': 4102444800,
  'refresh_token': 'refresh',
  'user': {
    'id': meId,
    'aud': 'authenticated',
    'email': email,
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-11-17T00:00:00Z',
  },
};

http.Client _client() => MockClient((request) async {
  final segments = request.url.pathSegments;
  final last = segments.isEmpty ? '' : segments.last;
  const json = {'content-type': 'application/json; charset=utf-8'};
  // Supabase Auth: sign in with a password, sign out.
  if (segments.contains('auth')) {
    if (last == 'token') {
      FakeData.signIns++;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['password'] == FakeData.wrongPassword) {
        return http.Response(
          jsonEncode({
            'code': 400,
            'error_code': 'invalid_credentials',
            'msg': 'Invalid login credentials',
          }),
          400,
          request: request,
          headers: {...json, 'x-supabase-api-version': '2024-01-01'},
        );
      }
      return http.Response(
        jsonEncode(_sessionJson()),
        200,
        request: request,
        headers: json,
      );
    }
    if (last == 'logout') return http.Response('', 204, request: request);
  }
  final rpcError = FakeData.rpcErrors[last];
  if (rpcError != null) {
    return http.Response(
      jsonEncode(rpcError.$2),
      rpcError.$1,
      request: request,
      headers: json,
    );
  }
  if (FakeData.rpcAnswers.containsKey(last)) {
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    FakeData.writes.add((last, body is Map<String, dynamic> ? body : const {}));
    return http.Response(
      jsonEncode(FakeData.rpcAnswers[last]),
      200,
      request: request,
      headers: json,
    );
  }
  // rides_public (0005) is a view over rides: same sample rows.
  final table = last == 'rides_public' ? 'rides' : last;
  if (request.method == 'POST' && request.body.isNotEmpty) {
    final body = jsonDecode(request.body);
    if (body is Map<String, dynamic>) FakeData.writes.add((last, body));
  }
  if (FakeData.offlineTables.contains(table)) {
    throw http.ClientException('offline (fake)', request.url);
  }
  var rows = FakeData.emptyTables.contains(table)
      ? <Map<String, dynamic>>[]
      : List<Map<String, dynamic>>.from(
          FakeData.tables()[table] ?? const <Map<String, dynamic>>[],
        );
  // A column can carry several filters (a departure window).
  request.url.queryParametersAll.forEach((key, values) {
    if (const {'select', 'order', 'limit', 'offset'}.contains(key)) {
      return;
    }
    if (key == 'or') {
      // Search's next-page cursor (RideService.searchRides): rides
      // after (departure_at, id).
      final m = RegExp(
        r'departure_at\.gt\."([^"]+)".*id\.gt\.([^)]+)\)',
      ).firstMatch(values.single);
      if (m == null) return;
      final after = DateTime.parse(m.group(1)!);
      rows = rows.where((row) {
        final at = DateTime.parse(row['departure_at'] as String);
        return at.isAfter(after) ||
            (at.isAtSameMomentAs(after) &&
                (row['id'] as String).compareTo(m.group(2)!) > 0);
      }).toList();
      return;
    }
    for (final value in values) {
      bool keep(Map<String, dynamic> row) {
        final v = row[key]?.toString();
        if (value.startsWith('eq.')) return v == value.substring(3);
        if (value.startsWith('neq.')) return v != value.substring(4);
        // Ranges: numbers as numbers, timestamps as instants.
        for (final (op, keepIf) in <(String, bool Function(int))>[
          ('gte.', (c) => c >= 0),
          ('gt.', (c) => c > 0),
          ('lte.', (c) => c <= 0),
          ('lt.', (c) => c < 0),
        ]) {
          if (!value.startsWith(op)) continue;
          if (v == null) return false;
          final want = value.substring(op.length);
          final a = num.tryParse(v), b = num.tryParse(want);
          final at = DateTime.tryParse(v), bt = DateTime.tryParse(want);
          final c = a != null && b != null
              ? a.compareTo(b)
              : at != null && bt != null
              ? at.compareTo(bt)
              : v.compareTo(want);
          return keepIf(c);
        }
        if (value.startsWith('in.(')) {
          return value
              .substring(4, value.length - 1)
              .split(',')
              .map((s) => s.replaceAll('"', ''))
              .contains(v);
        }
        return true;
      }

      rows = rows.where(keep).toList();
    }
  });
  final order = request.url.queryParameters['order'] ?? '';
  if (order.startsWith('departure_at')) {
    rows.sort((a, b) {
      final byTime = DateTime.parse(
        a['departure_at'] as String,
      ).compareTo(DateTime.parse(b['departure_at'] as String));
      return byTime != 0
          ? byTime
          : (a['id'] as String).compareTo(b['id'] as String);
    });
  }
  final limit = int.tryParse(request.url.queryParameters['limit'] ?? '');
  if (limit != null && rows.length > limit) rows = rows.sublist(0, limit);
  final single =
      request.headers['Accept']?.contains('vnd.pgrst.object') ?? false;
  final Object body = single ? (rows.isEmpty ? {} : rows.first) : rows;
  return http.Response(
    jsonEncode(body),
    200,
    request: request,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'content-range': '0-${rows.length}/${rows.length}',
    },
  );
});

/// Initializes Supabase once for the test file, signed in as [meId].
Future<void> initFakeSupabase() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  await Localities.load();
  await Supabase.initialize(
    url: 'https://fake.supabase.co',
    publishableKey: 'fake-key',
    httpClient: _client(),
    authOptions: const FlutterAuthClientOptions(
      localStorage: EmptyLocalStorage(),
      detectSessionInUri: false,
      autoRefreshToken: false,
    ),
  );
  await Supabase.instance.client.auth.setInitialSession(
    jsonEncode(_sessionJson()),
  );
}
