// SureSeat: API-level check of the row-level security rules.
//
// Talks to Supabase exactly like the app: the publishable key from
// env/dev.json, plus the access tokens of three throwaway accounts that this
// script signs up (email confirmation is off). Every row it creates belongs to
// those accounts; it never writes anyone else's data.
//
//   dart run tool/rls_check.dart              (reads env/dev.json)
//   dart run tool/rls_check.dart path/to.json
//
// Two paths are checked side by side since migration 0005: the RPCs the app
// calls (request_booking, accept_booking, ...) and the direct table writes
// of the build on Play internal testing (1.0.0+1), which must keep working
// until the contract migration.
//
// Never prints the key, passwords or tokens. Exit code 0 = every check passed.
// Test accounts use emails like sureseat-test-rls-a-<run>@example.com. Since
// migration 0006 each run deletes its own accounts at the end
// (delete_my_account), so nothing is left behind. Each run signs up fresh
// accounts, so the per-user rate limits (10 rides a day, 20 requests an
// hour) never carry over from one run to the next; no account publishes
// more than 9 rides.
//
// Since migration 0007 it also uploads tiny test images to the 'avatars'
// Storage bucket (deleted at the end, before the accounts) and files reports
// (deleted with test_delete_my_reports, migration 0008). Checks that need
// 0008's test hooks are reported as SKIP until it is applied; a SKIP is not
// a pass.
//
// Since migration 0009 (demo mode, section "Demo (0009)") one test account
// joins the demo world, and the script signs in once as the shared demo
// visitor (DEMO_EMAIL / DEMO_PASSWORD from the env file) to check that it
// sees only demo data; that is the only account it uses without having
// created it, and it only reads with it. (Its delete guard is tested in
// SQL that undoes itself: supabase/queries/24_test_demo_guard.sql.)

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

late final Uri _base;
late final String _key;

/// The shared demo account ("Try the demo", migration 0009), from the env
/// file; null when the env file has none.
String? _demoEmail;
String? _demoPassword;
final _client = http.Client();
var _passed = 0;

/// Server time minus this computer's time, from the HTTP Date header of each
/// response. Departure times are set and judged by the database's clock, so
/// "tomorrow" must be the server's tomorrow even if this PC's clock is off.
var _skew = Duration.zero;

/// Now, by the server's clock (to the second).
DateTime _now() => DateTime.now().add(_skew);

/// The calendar day in Tunisia (UTC+1 all year) of an instant.
DateTime _tunisDay(DateTime t) {
  final local = t.toUtc().add(const Duration(hours: 1));
  return DateTime.utc(local.year, local.month, local.day);
}

final _failures = <String>[];
final _skipped = <String>[];
final _createdRides = <String, _Account>{}; // ride id -> its driver
final _accounts = <_Account>[]; // deleted at the end of the run
final _storageFiles =
    <(_Account, String)>[]; // avatars paths, deleted at the end

/// Migration 0008's test hooks (test_ban_me, test_delete_my_reports) exist.
var _hooks = false;

Future<void> main(List<String> args) async {
  final envPath = args.isNotEmpty ? args.first : 'env/dev.json';
  final env =
      jsonDecode(await File(envPath).readAsString()) as Map<String, dynamic>;
  _base = Uri.parse(env['SUPABASE_URL'] as String);
  _key = env['SUPABASE_PUBLISHABLE_KEY'] as String;
  _demoEmail = env['DEMO_EMAIL'] as String?;
  _demoPassword = env['DEMO_PASSWORD'] as String?;

  try {
    await _run();
  } catch (e) {
    _expect('script ran to the end', false, '$e');
  } finally {
    // Delete any test ride still there (bookings and messages cascade),
    // then the run's accounts (0006: profile, phone, bookings, messages and
    // threads go with them).
    for (final entry in _createdRides.entries) {
      await _rest(
        'DELETE',
        'rides',
        token: entry.value.token,
        query: {'id': 'eq.${entry.key}'},
      );
    }
    // Photos are not deleted with an account (Storage files): remove them
    // first. Then the reports the run filed (0008), which outlive accounts.
    var filesLeft = 0;
    for (final (acc, path) in _storageFiles) {
      final r = await _storage(
        'DELETE',
        'object/avatars',
        token: acc.token,
        json: {
          'prefixes': [path],
        },
      );
      if (r.status >= 300 || r.rows.isEmpty) filesLeft++;
    }
    if (_hooks) {
      for (final acc in _accounts) {
        await _rpc('test_delete_my_reports', token: acc.token);
      }
    }
    var deleted = 0;
    for (final acc in _accounts) {
      if (await _deleteAccount(acc)) deleted++;
    }
    if (_accounts.isNotEmpty) {
      _section('Clean-up');
      if (_storageFiles.isNotEmpty) {
        _expect(
          'the run deleted its ${_storageFiles.length} test photos',
          filesLeft == 0,
          '$filesLeft left',
        );
      }
      _expect(
        'the run deleted its ${_accounts.length} test accounts',
        deleted == _accounts.length,
        '$deleted of ${_accounts.length} deleted',
      );
    }
    _client.close();
  }

  stdout.writeln(
    '\n$_passed passed, ${_failures.length} failed, '
    '${_skipped.length} skipped',
  );
  for (final f in _failures) {
    stdout.writeln('  FAILED: $f');
  }
  for (final s in _skipped) {
    stdout.writeln('  SKIPPED: $s');
  }
  exit(_failures.isEmpty ? 0 : 1);
}

Future<void> _run() async {
  final run = (DateTime.now().millisecondsSinceEpoch % 100000000).toString();

  // ── 1. Logged out ─────────────────────────────────────────────────────────
  _section('Logged out (publishable key only)');
  for (final table in const [
    'users',
    'rides',
    'rides_public',
    'bookings',
    'conversations',
    'messages',
  ]) {
    final r = await _rest('GET', table, query: {'select': '*'});
    // 200 + [] = RLS hides every row; 401 = anon has no grant at all on the
    // table (conversations, 0004). Both mean a logged-out user sees nothing.
    _expect(
      'logged-out request on $table returns no rows',
      (r.status == 200 || r.status == 401) && r.rows.isEmpty,
      'HTTP ${r.status}, ${r.rows.length} rows',
    );
  }
  final anonRpc = await _rpc(
    'request_booking',
    params: {'p_ride_id': '00000000-0000-4000-8000-000000000000'},
  );
  _expect(
    'logged-out cannot call the booking functions',
    anonRpc.status == 401 || anonRpc.status == 403,
    anonRpc.error,
  );

  // ── 2. Sign-up and profile trigger ────────────────────────────────────────
  // A drives; B books A's ride; C only writes to A (no booking). C is the
  // outsider that proves B's and C's threads are private from each other.
  _section('Sign-up and profile trigger');
  final a = await _signUp('a', run);
  final b = await _signUp('b', run);
  final c = await _signUp('c', run);
  _expect(
    'three test accounts signed up with a session',
    a != null && b != null && c != null,
  );
  if (a == null || b == null || c == null) return;
  stdout.writeln('  (test accounts: ${a.email}, ${b.email}, ${c.email})');
  for (final acc in [a, b, c]) {
    final name = await _profileName(acc, acc.id);
    _expect(
      'trigger created the profile "${acc.name}"',
      name == acc.name,
      'got ${name ?? 'no row'}',
    );
  }

  // ── 3. Rides belong to their driver ───────────────────────────────────────
  _section('Rides');
  // The Play build's insert: text columns only, tomorrow at 08:00, and a
  // driver_name the client chose (rides_public must not trust it).
  final tomorrow = _tunisDay(_now().add(const Duration(days: 1)));
  Map<String, dynamic> ride(_Account driver, int seats) => {
    'driver_id': driver.id,
    'driver_name': 'Forged Name',
    'driver_initials': 'FN',
    'departure': 'Tunis',
    'destination': 'Sousse',
    'time': '08:00',
    'ride_date': _date(tomorrow),
    'price': '10 DT',
    'available_seats': seats,
    'is_daily': false,
    'description': 'RLS check $run',
  };
  // The app's current insert: the new columns, names for the old build.
  Map<String, dynamic> newRide(_Account driver, int seats, {DateTime? at}) => {
    'driver_id': driver.id,
    'departure': 'Sousse',
    'destination': 'Sfax',
    'departure_at': (at ?? _now().add(const Duration(days: 2)))
        .toUtc()
        .toIso8601String(),
    'price_tnd': 12.5,
    'seats_total': seats,
    'description': 'RLS check $run',
  };
  Future<String?> publish(Map<String, dynamic> body) async {
    final res = await _rest('POST', 'rides', token: a.token, body: body);
    final id = _createdId(res);
    if (id != null) _createdRides[id] = a;
    return id;
  }

  var r = await _rest('POST', 'rides', token: a.token, body: ride(a, 2));
  final r1 = _createdId(r);
  _expect(
    'A publishes a ride the way the Play build does (text columns)',
    r1 != null,
    r.error,
  );
  if (r1 == null) return;
  _createdRides[r1] = a;

  r = await _rest(
    'GET',
    'rides',
    token: a.token,
    query: {
      'select':
          'departure_at,price_tnd,seats_total,status,origin_id,destination_gov',
      'id': 'eq.$r1',
    },
  );
  final filled = r.rows.isEmpty
      ? const <String, dynamic>{}
      : r.rows.first as Map;
  final departure = DateTime.tryParse('${filled['departure_at']}')?.toUtc();
  _expect(
    'the trigger fills departure_at (08:00 in Tunis), price, seats, status, city ids',
    departure == DateTime.utc(tomorrow.year, tomorrow.month, tomorrow.day, 7) &&
        filled['price_tnd'] == 10 &&
        filled['seats_total'] == 2 &&
        filled['status'] == 'scheduled' &&
        filled['origin_id'] == 'tn-tunis-tunis' &&
        filled['destination_gov'] == 'tn-sousse',
    '$filled',
  );

  r = await _rest(
    'GET',
    'rides_public',
    token: b.token,
    query: {'select': 'driver_name,driver_initials', 'id': 'eq.$r1'},
  );
  _expect(
    "rides_public shows the driver's real name, not the client's",
    r.rows.length == 1 && r.rows.first['driver_name'] == a.name,
    '${r.rows.isEmpty ? 'no row' : r.rows.first['driver_name']}',
  );

  final r2 = await publish(newRide(a, 1));
  _expect('A publishes a one-seat ride with the new columns only', r2 != null);
  if (r2 == null) return;
  r = await _rest(
    'GET',
    'rides',
    token: a.token,
    query: {
      'select': 'departure_at,time,ride_date,price,available_seats,driver_name',
      'id': 'eq.$r2',
    },
  );
  final old = r.rows.isEmpty ? const <String, dynamic>{} : r.rows.first as Map;
  // Tunisia is UTC+1 all year.
  final tunis = DateTime.tryParse(
    '${old['departure_at']}',
  )?.toUtc().add(const Duration(hours: 1));
  _expect(
    'the trigger fills the old columns the Play build reads',
    tunis != null &&
        old['time'] == '${_two(tunis.hour)}:${_two(tunis.minute)}' &&
        old['ride_date'] == _date(tunis) &&
        old['price'] == '12.5 DT' &&
        old['available_seats'] == 1 &&
        old['driver_name'] == a.name,
    '$old',
  );

  final r5 = await publish({
    ...newRide(a, 3),
    'status': 'cancelled',
    'available_seats': 0,
    'cancel_reason': 'x',
  });
  r = await _rest(
    'GET',
    'rides',
    token: a.token,
    query: {
      'select': 'status,available_seats,cancel_reason',
      'id': 'eq.${r5 ?? ''}',
    },
  );
  _expect(
    'a client cannot publish a ride with its own status or free seats',
    r.rows.length == 1 &&
        r.rows.first['status'] == 'scheduled' &&
        r.rows.first['available_seats'] == 3 &&
        r.rows.first['cancel_reason'] == null,
    r.rows.isEmpty ? r.error : '${r.rows.first}',
  );
  if (r5 == null) return;

  r = await _rest('POST', 'rides', token: a.token, body: ride(b, 2));
  if (_createdId(r) case final id?) _createdRides[id] = b;
  _expect(
    "A cannot publish a ride in B's name",
    r.status == 403,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'PATCH',
    'rides',
    token: b.token,
    query: {'id': 'eq.$r1'},
    body: {'price': '0 DT'},
  );
  final price = await _rideField(a, r1, 'price');
  _expect(
    "B cannot edit A's ride",
    r.rows.isEmpty && price == '10 DT',
    'HTTP ${r.status}, price now $price',
  );

  r = await _rest('DELETE', 'rides', token: b.token, query: {'id': 'eq.$r1'});
  final stillThere = await _rideField(a, r1, 'id') == r1;
  _expect(
    "B cannot delete A's ride",
    r.rows.isEmpty && stillThere,
    'HTTP ${r.status}, still there: $stillThere',
  );

  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r1'},
    body: {'driver_id': b.id},
  );
  final driver = await _rideField(a, r1, 'driver_id');
  _expect(
    'A cannot hand their ride over to B',
    r.status == 403 && driver == a.id,
    'HTTP ${r.status}',
  );

  // ── 4. Profiles belong to their owner ─────────────────────────────────────
  _section('Profiles');
  r = await _rest(
    'PATCH',
    'users',
    token: b.token,
    query: {'id': 'eq.${a.id}'},
    body: {'full_name': 'x'},
  );
  _expect(
    'B cannot rename A',
    r.rows.isEmpty && await _profileName(a, a.id) == a.name,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'DELETE',
    'users',
    token: b.token,
    query: {'id': 'eq.${a.id}'},
  );
  _expect(
    "B cannot delete A's profile",
    r.rows.isEmpty && await _profileName(a, a.id) == a.name,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'PATCH',
    'users',
    token: a.token,
    query: {'id': 'eq.${a.id}'},
    body: {'full_name': a.name},
  );
  _expect('A can edit their own profile', r.rows.length == 1, r.error);

  // ── 5. Bookings, the Play build's way (direct table writes) ──────────────
  _section("Bookings through the Play build's direct writes");
  Map<String, dynamic> booking(
    String rideId,
    String passengerId, [
    String status = 'pending',
  ]) => {'ride_id': rideId, 'passenger_id': passengerId, 'status': status};

  r = await _rest('POST', 'bookings', token: a.token, body: booking(r1, a.id));
  _expect('A cannot book their own ride', r.status == 403, 'HTTP ${r.status}');

  r = await _rest('POST', 'bookings', token: b.token, body: booking(r1, a.id));
  _expect(
    "B cannot request a seat in A's name",
    r.status == 403,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'POST',
    'bookings',
    token: b.token,
    body: booking(r1, b.id, 'accepted'),
  );
  _expect(
    'B cannot create an already-accepted booking',
    r.status == 403,
    'HTTP ${r.status}',
  );

  r = await _rest('POST', 'bookings', token: b.token, body: booking(r1, b.id));
  final bk1 = _createdId(r);
  _expect("B requests a seat on A's ride", bk1 != null, r.error);
  if (bk1 == null) return;

  r = await _rest('POST', 'bookings', token: b.token, body: booking(r1, b.id));
  _expect(
    'B cannot hold two active requests on the same ride',
    r.status == 409,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'PATCH',
    'bookings',
    token: b.token,
    query: {'id': 'eq.$bk1'},
    body: {'status': 'accepted'},
  );
  _expect(
    'B cannot accept their own request',
    r.rows.isEmpty && await _bookingStatus(a, bk1) == 'pending',
    'HTTP ${r.status}',
  );

  r = await _rest(
    'PATCH',
    'bookings',
    token: a.token,
    query: {'id': 'eq.$bk1'},
    body: {'status': 'cancelled'},
  );
  _expect(
    'the driver can only accept or refuse (not set "cancelled")',
    (r.status == 403 || r.code == 'SS003') &&
        await _bookingStatus(a, bk1) == 'pending',
    r.error,
  );

  r = await _rest(
    'PATCH',
    'bookings',
    token: a.token,
    query: {'id': 'eq.$bk1'},
    body: {'status': 'rejected'},
  );
  _expect(
    'the driver refuses the request',
    r.rows.length == 1 && r.rows.first['status'] == 'rejected',
    r.error,
  );

  r = await _rest('POST', 'bookings', token: b.token, body: booking(r1, b.id));
  final bk2 = _createdId(r);
  _expect(
    'B can request the same ride again after a refusal',
    bk2 != null,
    r.error,
  );
  if (bk2 != null) {
    // The Play build first writes the seat count itself, then the status.
    r = await _rest(
      'PATCH',
      'rides',
      token: a.token,
      query: {'id': 'eq.$r1'},
      body: {'available_seats': 1},
    );
    _expect(
      "the Play build's own seat write succeeds but changes nothing",
      r.status == 200 && await _rideField(a, r1, 'available_seats') == '2',
      r.error,
    );
    r = await _rest(
      'PATCH',
      'bookings',
      token: a.token,
      query: {'id': 'eq.$bk2'},
      body: {'status': 'accepted'},
    );
    _expect(
      'the driver accepts the new request (Play build path)',
      r.rows.length == 1 && r.rows.first['status'] == 'accepted',
      r.error,
    );
    _expect(
      'accepting took exactly one seat, on the server',
      await _rideField(a, r1, 'available_seats') == '1',
    );
  }

  r = await _rest(
    'GET',
    'bookings',
    token: b.token,
    query: {'select': 'id,passenger_id'},
  );
  _expect(
    'B sees only their own bookings',
    r.status == 200 &&
        r.rows.length == 2 &&
        r.rows.every((x) => x['passenger_id'] == b.id),
    '${r.rows.length} rows',
  );

  r = await _rest(
    'GET',
    'bookings',
    token: a.token,
    query: {'select': 'id,ride_id'},
  );
  _expect(
    'A sees only the bookings on their own rides',
    r.status == 200 &&
        r.rows.length == 2 &&
        r.rows.every((x) => x['ride_id'] == r1),
    '${r.rows.length} rows',
  );

  // ── 6. Private conversations (0004) ───────────────────────────────────────
  // r1: A's ride, B has an accepted booking, C has none. r2: nobody booked.
  _section('Private conversations');
  Map<String, dynamic> thread(String rideId, String passengerId) => {
    'ride_id': rideId,
    'passenger_id': passengerId,
  };
  Map<String, dynamic> msg(String conversationId, String senderId) => {
    'conversation_id': conversationId,
    'sender_id': senderId,
    'content': 'RLS check $run',
  };

  r = await _rest(
    'POST',
    'conversations',
    token: c.token,
    body: thread(r1, c.id),
  );
  final cvC = _createdId(r);
  _expect(
    "C (no booking) opens a thread with A about A's ride",
    cvC != null,
    r.error,
  );
  if (cvC == null) return;

  r = await _rest('POST', 'messages', token: c.token, body: msg(cvC, c.id));
  final mC = _createdId(r);
  _expect('C writes in their thread', mC != null, r.error);

  r = await _rest(
    'GET',
    'messages',
    token: a.token,
    query: {'select': 'id', 'conversation_id': 'eq.$cvC'},
  );
  _expect(
    "the driver A reads C's thread",
    r.rows.length == 1,
    '${r.rows.length} rows',
  );

  r = await _rest('POST', 'messages', token: a.token, body: msg(cvC, a.id));
  _expect("the driver A replies in C's thread", _createdId(r) != null, r.error);

  r = await _rest(
    'GET',
    'conversations',
    token: b.token,
    query: {'select': 'id', 'id': 'eq.$cvC'},
  );
  _expect(
    "B cannot see C's thread",
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );

  r = await _rest(
    'GET',
    'messages',
    token: b.token,
    query: {'select': 'id', 'conversation_id': 'eq.$cvC'},
  );
  _expect(
    "B cannot read C's messages",
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );

  r = await _rest('POST', 'messages', token: b.token, body: msg(cvC, b.id));
  _expect("B cannot write in C's thread", r.status == 403, 'HTTP ${r.status}');

  r = await _rest('POST', 'messages', token: b.token, body: msg(cvC, c.id));
  _expect('B cannot write as C', r.status == 403, 'HTTP ${r.status}');

  r = await _rest(
    'POST',
    'conversations',
    token: c.token,
    body: thread(r1, c.id),
  );
  _expect(
    'C cannot open a second thread on the same ride',
    r.status == 409,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'POST',
    'conversations',
    token: c.token,
    body: thread(r1, b.id),
  );
  _expect(
    "C cannot open a thread in B's name",
    r.status == 403,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'POST',
    'conversations',
    token: a.token,
    body: thread(r1, a.id),
  );
  _expect(
    'A cannot open a passenger thread on their own ride',
    r.status == 403,
    'HTTP ${r.status}',
  );

  r = await _rest(
    'POST',
    'conversations',
    token: a.token,
    body: thread(r1, b.id),
  );
  final cvB = _createdId(r);
  _expect(
    'the driver A opens a thread with B, who booked the ride',
    cvB != null,
    r.error,
  );

  r = await _rest(
    'POST',
    'conversations',
    token: a.token,
    body: thread(r2, c.id),
  );
  _expect(
    'the driver cannot open a thread with someone who did not book',
    r.status == 403,
    'HTTP ${r.status}',
  );

  if (cvB != null) {
    r = await _rest(
      'GET',
      'conversations',
      token: c.token,
      query: {'select': 'id', 'id': 'eq.$cvB'},
    );
    _expect(
      "C cannot see B's thread",
      r.status == 200 && r.rows.isEmpty,
      '${r.rows.length} rows',
    );
  }

  r = await _rest(
    'GET',
    'conversations',
    token: a.token,
    query: {'select': 'id'},
  );
  _expect(
    "the driver's inbox has exactly the two threads on their ride",
    r.rows.length == 2,
    '${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'conversations',
    token: b.token,
    query: {'select': 'id'},
  );
  _expect(
    "B's inbox has only B's thread",
    r.rows.length == 1 && r.rows.first['id'] == cvB,
    '${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'conversations',
    token: c.token,
    query: {'select': 'id'},
  );
  _expect(
    "C's inbox has only C's thread",
    r.rows.length == 1 && r.rows.first['id'] == cvC,
    '${r.rows.length} rows',
  );

  if (mC != null) {
    r = await _rest(
      'PATCH',
      'messages',
      token: a.token,
      query: {'id': 'eq.$mC'},
      body: {'content': 'edited'},
    );
    _expect("A cannot edit C's message", r.rows.isEmpty, 'HTTP ${r.status}');
    r = await _rest(
      'DELETE',
      'messages',
      token: c.token,
      query: {'id': 'eq.$mC'},
    );
    _expect(
      'messages cannot be deleted, even by their sender',
      r.rows.isEmpty,
      'HTTP ${r.status}',
    );
  }

  r = await _rest('GET', 'rides', query: {'select': 'id', 'id': 'eq.$r1'});
  _expect(
    'logged-out cannot see the test ride',
    r.rows.isEmpty,
    'HTTP ${r.status}',
  );
  r = await _rest(
    'GET',
    'conversations',
    query: {'select': 'id', 'ride_id': 'eq.$r1'},
  );
  _expect(
    'logged-out cannot see the test threads',
    r.rows.isEmpty,
    'HTTP ${r.status}',
  );
  r = await _rest(
    'GET',
    'messages',
    query: {'select': 'id', 'conversation_id': 'eq.$cvC'},
  );
  _expect(
    'logged-out cannot read the test messages',
    r.rows.isEmpty,
    'HTTP ${r.status}',
  );

  // ── 7. The last seat, two accepts at the same moment (RPC) ───────────────
  _section('Last seat: two accept_booking calls at the same moment');
  String? rpcId(_Res res) =>
      res.status == 200 ? res.map['id'] as String? : null;

  final r3 = await publish(newRide(a, 1));
  _expect('A publishes another one-seat ride', r3 != null);
  if (r3 == null) return;
  r = await _rpc('request_booking', token: b.token, params: {'p_ride_id': r3});
  final q3b = rpcId(r);
  _expect(
    'B requests a seat with request_booking',
    q3b != null && r.map['status'] == 'pending' && r.map['seats'] == 1,
    r.error,
  );
  r = await _rpc('request_booking', token: c.token, params: {'p_ride_id': r3});
  final q3c = rpcId(r);
  _expect('C requests the same seat', q3c != null, r.error);
  if (q3b == null || q3c == null) return;

  final race = await Future.wait([
    _rpc('accept_booking', token: a.token, params: {'p_booking_id': q3b}),
    _rpc('accept_booking', token: a.token, params: {'p_booking_id': q3c}),
  ]);
  _expect(
    'two parallel accepts on the last seat: exactly one wins, '
    'the other gets ride_full',
    race.where((x) => x.status == 200).length == 1 &&
        race.where((x) => x.code == 'SS001').length == 1,
    race.map((x) => x.error).join(' | '),
  );
  r = await _rest(
    'GET',
    'rides_public',
    token: a.token,
    query: {'select': 'available_seats,is_full', 'id': 'eq.$r3'},
  );
  _expect(
    'the ride is full: 0 seats, is_full, never below 0',
    r.rows.length == 1 &&
        r.rows.first['available_seats'] == 0 &&
        r.rows.first['is_full'] == true,
    '${r.rows}',
  );
  // Who won decides who plays which part below.
  final bWon = race.first.status == 200;
  final winner = bWon ? b : c;
  final loser = bWon ? c : b;
  final winnerBooking = bWon ? q3b : q3c;
  final loserBooking = bWon ? q3c : q3b;
  _expect(
    'the winner is accepted, the other request is still pending',
    await _bookingStatus(a, winnerBooking) == 'accepted' &&
        await _bookingStatus(a, loserBooking) == 'pending',
  );

  // ── 8. The same race through the Play build's direct writes ──────────────
  _section("Last seat: the Play build's accept, twice at the same moment");
  r = await _rest('POST', 'rides', token: a.token, body: ride(a, 1));
  final r4 = _createdId(r);
  if (r4 != null) _createdRides[r4] = a;
  _expect(
    'A publishes a one-seat ride the Play build way',
    r4 != null,
    r.error,
  );
  if (r4 == null) return;
  r = await _rest('POST', 'bookings', token: b.token, body: booking(r4, b.id));
  final q4b = _createdId(r);
  r = await _rest('POST', 'bookings', token: c.token, body: booking(r4, c.id));
  final q4c = _createdId(r);
  _expect(
    'B and C request it with direct inserts',
    q4b != null && q4c != null,
    r.error,
  );
  if (q4b == null || q4c == null) return;
  // What the Play build does on "Accept": write the seats, then the status.
  Future<_Res> oldAccept(String bookingId) async {
    await _rest(
      'PATCH',
      'rides',
      token: a.token,
      query: {'id': 'eq.$r4'},
      body: {'available_seats': 0},
    );
    return _rest(
      'PATCH',
      'bookings',
      token: a.token,
      query: {'id': 'eq.$bookingId'},
      body: {'status': 'accepted'},
    );
  }

  final oldRace = await Future.wait([oldAccept(q4b), oldAccept(q4c)]);
  _expect(
    'two parallel Play build accepts on the last seat: exactly one wins',
    oldRace.where((x) => x.rows.length == 1).length == 1 &&
        oldRace.where((x) => x.code == 'SS001').length == 1,
    oldRace.map((x) => x.error).join(' | '),
  );
  _expect(
    'that ride has 0 seats left, not fewer',
    await _rideField(a, r4, 'available_seats') == '0',
  );
  final bWonOld = oldRace.first.rows.length == 1;
  final oldWinner = bWonOld ? b : c;
  final oldLoser = bWonOld ? c : b;
  final oldWinnerBooking = bWonOld ? q4b : q4c;
  final oldLoserBooking = bWonOld ? q4c : q4b;

  // ── 9. Cancelling gives the seat back ─────────────────────────────────────
  _section('Cancelling gives the seat back');
  r = await _rpc(
    'cancel_booking',
    token: loser.token,
    params: {'p_booking_id': winnerBooking},
  );
  _expect(
    "a passenger cannot cancel someone else's booking",
    r.status == 403,
    r.error,
  );
  r = await _rpc(
    'cancel_booking',
    token: loser.token,
    params: {'p_booking_id': loserBooking, 'p_reason': 'Found another ride'},
  );
  _expect(
    'a passenger withdraws a pending request',
    r.status == 200 &&
        r.map['status'] == 'cancelled' &&
        r.map['cancelled_by'] == 'passenger',
    r.error,
  );
  _expect(
    'withdrawing a pending request frees no seat',
    await _rideField(a, r3, 'available_seats') == '0',
  );
  r = await _rpc(
    'cancel_booking',
    token: winner.token,
    params: {'p_booking_id': winnerBooking, 'p_reason_code': 'no_such_code'},
  );
  _expect('an unknown reason code is refused', r.code == 'SS005', r.error);
  r = await _rpc(
    'cancel_booking',
    token: winner.token,
    params: {
      'p_booking_id': winnerBooking,
      'p_reason_code': 'schedule_change',
      'p_reason': 'Plans changed',
    },
  );
  _expect(
    'the accepted passenger cancels, with a reason code and text',
    r.status == 200 &&
        r.map['status'] == 'cancelled' &&
        r.map['cancel_reason_code'] == 'schedule_change' &&
        r.map['cancel_reason'] == 'Plans changed',
    r.error,
  );
  _expect(
    'cancelling an accepted booking gives the seat back',
    await _rideField(a, r3, 'available_seats') == '1',
  );
  r = await _rpc(
    'cancel_booking',
    token: winner.token,
    params: {'p_booking_id': winnerBooking},
  );
  _expect(
    'a cancelled booking cannot be cancelled again',
    r.code == 'SS003',
    r.error,
  );
  r = await _rpc(
    'request_booking',
    token: loser.token,
    params: {'p_ride_id': r3},
  );
  final again = rpcId(r);
  _expect(
    'after cancelling, a passenger can request the ride again',
    again != null,
    r.error,
  );
  if (again != null) {
    r = await _rpc(
      'accept_booking',
      token: a.token,
      params: {'p_booking_id': again},
    );
    _expect(
      'the driver accepts it: the freed seat is taken again',
      r.status == 200 && await _rideField(a, r3, 'available_seats') == '0',
      r.error,
    );
    r = await _rpc(
      'cancel_booking',
      token: a.token,
      params: {'p_booking_id': again, 'p_reason': 'Car problem'},
    );
    _expect(
      'the driver removes an accepted passenger (cancelled_by driver)',
      r.status == 200 && r.map['cancelled_by'] == 'driver',
      r.error,
    );
    _expect(
      'removing a passenger gives the seat back',
      await _rideField(a, r3, 'available_seats') == '1',
    );
  }

  // ── 10. Seats and status only through the functions ──────────────────────
  // r4 has an accepted booking; r3 has none any more.
  _section('Clients cannot write seats or status');
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r4'},
    body: {'available_seats': 1},
  );
  _expect(
    'the driver cannot give seats back by writing available_seats',
    await _rideField(a, r4, 'available_seats') == '0',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r4'},
    body: {'status': 'cancelled'},
  );
  _expect(
    'the driver cannot write the ride status',
    await _rideField(a, r4, 'status') == 'scheduled',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r4'},
    body: {'seats_total': 4},
  );
  _expect(
    'after an acceptance, the seat count is frozen',
    r.code == 'SS004' && await _rideField(a, r4, 'seats_total') == '1',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r4'},
    body: {'ride_date': _date(_tunisDay(_now().add(const Duration(days: 5))))},
  );
  _expect(
    'after an acceptance, the date is frozen',
    r.code == 'SS004',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r4'},
    body: {'description': 'Edited $run'},
  );
  _expect(
    'after an acceptance, the description can still change',
    r.rows.length == 1 && r.rows.first['description'] == 'Edited $run',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'bookings',
    token: a.token,
    query: {'id': 'eq.$oldWinnerBooking'},
    body: {'seats': 2},
  );
  _expect(
    'the driver cannot change the seats of a booking',
    r.status == 403,
    r.error,
  );
  r = await _rest(
    'PATCH',
    'bookings',
    token: a.token,
    query: {'id': 'eq.$oldWinnerBooking'},
    body: {'status': 'pending'},
  );
  _expect(
    'an accepted booking cannot be set back to pending',
    r.code == 'SS003' &&
        await _bookingStatus(a, oldWinnerBooking) == 'accepted',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'bookings',
    token: oldWinner.token,
    query: {'id': 'eq.$oldWinnerBooking'},
    body: {'status': 'cancelled'},
  );
  _expect(
    'a passenger cannot write their booking status directly',
    r.rows.isEmpty && await _bookingStatus(a, oldWinnerBooking) == 'accepted',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r3'},
    body: {'seats_total': 9},
  );
  _expect('seats stay within 1..8', r.status == 400, r.error);
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r3'},
    body: {'seats_total': 2},
  );
  _expect(
    'before any acceptance the driver can change the seat count',
    r.rows.length == 1 && r.rows.first['available_seats'] == 2,
    r.error,
  );
  r = await _rpc(
    'accept_booking',
    token: oldLoser.token,
    params: {'p_booking_id': oldLoserBooking},
  );
  _expect(
    'a passenger cannot accept their own request',
    r.status == 403,
    r.error,
  );
  r = await _rpc(
    'reject_booking',
    token: oldLoser.token,
    params: {'p_booking_id': oldLoserBooking},
  );
  _expect('a passenger cannot refuse requests', r.status == 403, r.error);
  r = await _rpc('request_booking', token: a.token, params: {'p_ride_id': r3});
  _expect(
    'a driver cannot request a seat on their own ride',
    r.status == 403,
    r.error,
  );

  // ── 11. Past, full and cancelled rides cannot be booked ──────────────────
  _section('Past, full and cancelled rides cannot be booked');
  // 0006: the server refuses a past or far departure and a price over 100
  // TND, and a departure can't be moved into the past. A ride that really
  // leaves is published 25 s ahead, then the check waits for it.
  r = await _rest(
    'POST',
    'rides',
    token: a.token,
    body: newRide(a, 2, at: _now().subtract(const Duration(days: 1))),
  );
  _expect(
    'publishing a ride dated yesterday is refused',
    r.code == 'SS005',
    r.error,
  );
  r = await _rest(
    'POST',
    'rides',
    token: a.token,
    body: newRide(a, 2, at: _now().add(const Duration(days: 200))),
  );
  _expect(
    'publishing a ride 200 days ahead is refused',
    r.code == 'SS005',
    r.error,
  );
  r = await _rest(
    'POST',
    'rides',
    token: a.token,
    body: {...newRide(a, 2), 'price_tnd': 150},
  );
  _expect(
    'a price over 100 TND per seat is refused',
    r.code == 'SS005',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r3'},
    body: {
      'departure_at': _now()
          .subtract(const Duration(hours: 1))
          .toUtc()
          .toIso8601String(),
    },
  );
  _expect(
    'a departure cannot be moved into the past',
    r.code == 'SS005',
    r.error,
  );

  final leavesAt = _now().add(const Duration(seconds: 25));
  final soon = await publish(newRide(a, 2, at: leavesAt));
  _expect('A publishes a ride leaving in 25 seconds', soon != null);
  if (soon != null) {
    r = await _rpc(
      'request_booking',
      token: b.token,
      params: {'p_ride_id': soon},
    );
    final late = rpcId(r);
    _expect('B requests a seat before it leaves', late != null, r.error);
    final wait = leavesAt.difference(_now()) + const Duration(seconds: 3);
    if (!wait.isNegative) await Future<void>.delayed(wait);
    r = await _rpc(
      'request_booking',
      token: c.token,
      params: {'p_ride_id': soon},
    );
    _expect(
      'request_booking refuses a ride that has left',
      r.code == 'SS002',
      r.error,
    );
    r = await _rest(
      'POST',
      'bookings',
      token: c.token,
      body: booking(soon, c.id),
    );
    _expect('the direct insert refuses it too', r.status == 403, r.error);
    if (late != null) {
      r = await _rpc(
        'accept_booking',
        token: a.token,
        params: {'p_booking_id': late},
      );
      _expect(
        'a request on a departed ride cannot be accepted (it expires)',
        r.code == 'SS002' && await _bookingStatus(a, late) == 'pending',
        r.error,
      );
    }
  }

  r = await _rpc(
    'cancel_booking',
    token: oldLoser.token,
    params: {'p_booking_id': oldLoserBooking},
  );
  _expect(
    'the losing passenger of the Play build race withdraws',
    r.status == 200,
    r.error,
  );
  r = await _rpc(
    'request_booking',
    token: oldLoser.token,
    params: {'p_ride_id': r4},
  );
  _expect('request_booking refuses a full ride', r.code == 'SS001', r.error);
  r = await _rest(
    'POST',
    'bookings',
    token: oldLoser.token,
    body: booking(r4, oldLoser.id),
  );
  _expect(
    'the direct insert refuses a full ride too',
    r.status == 403,
    r.error,
  );

  r = await _rpc('request_booking', token: c.token, params: {'p_ride_id': r5});
  final q5 = rpcId(r);
  _expect(
    'C requests a seat on a ride that will be cancelled',
    q5 != null,
    r.error,
  );
  r = await _rpc(
    'cancel_ride',
    token: b.token,
    params: {'p_ride_id': r5, 'p_reason_code': 'schedule_change'},
  );
  _expect('only the driver can cancel a ride', r.status == 403, r.error);
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {'p_ride_id': r5, 'p_reason_code': 'other', 'p_reason': '  '},
  );
  _expect('"other" needs a few words', r.code == 'SS005', r.error);
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {'p_ride_id': r5, 'p_reason_code': 'account_deleted'},
  );
  _expect(
    'a client cannot use the account_deleted code',
    r.code == 'SS005',
    r.error,
  );
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {
      'p_ride_id': r5,
      'p_reason_code': 'car_breakdown',
      'p_reason': 'Courroie',
    },
  );
  _expect(
    'the driver cancels the ride with a reason code and text',
    r.status == 200 &&
        r.map['status'] == 'cancelled' &&
        r.map['cancel_reason_code'] == 'car_breakdown' &&
        r.map['cancel_reason'] == 'Courroie',
    r.error,
  );
  if (q5 != null) {
    r = await _rest(
      'GET',
      'bookings',
      token: c.token,
      query: {
        'select': 'status,cancelled_by,cancel_reason_code',
        'id': 'eq.$q5',
      },
    );
    _expect(
      "the passenger's booking is cancelled by the driver, with the code",
      r.rows.length == 1 &&
          r.rows.first['status'] == 'cancelled' &&
          r.rows.first['cancelled_by'] == 'driver' &&
          r.rows.first['cancel_reason_code'] == 'car_breakdown',
      '${r.rows}',
    );
  }
  r = await _rpc('request_booking', token: b.token, params: {'p_ride_id': r5});
  _expect(
    'request_booking refuses a cancelled ride',
    r.code == 'SS002',
    r.error,
  );
  r = await _rest('POST', 'bookings', token: b.token, body: booking(r5, b.id));
  _expect(
    'the direct insert refuses a cancelled ride too',
    r.status == 403,
    r.error,
  );
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {'p_ride_id': r5, 'p_reason_code': 'other', 'p_reason': 'Again'},
  );
  _expect(
    'a cancelled ride cannot be cancelled again',
    r.code == 'SS002',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$r5'},
    body: {'price_tnd': 5},
  );
  _expect(
    'a cancelled ride cannot be edited (except its description)',
    r.code == 'SS004',
    r.error,
  );
  Future<int> sees(_Account viewer) async => (await _rest(
    'GET',
    'rides_public',
    token: viewer.token,
    query: {'select': 'id', 'id': 'eq.$r5'},
  )).rows.length;
  final seenBy = [await sees(a), await sees(c), await sees(b)];
  _expect(
    'a cancelled ride stays visible to its driver and passenger only',
    seenBy[0] == 1 && seenBy[1] == 1 && seenBy[2] == 0,
    'driver ${seenBy[0]}, passenger ${seenBy[1]}, outsider ${seenBy[2]}',
  );

  // ── 12. Deleting a ride deletes its bookings and messages ────────────────
  _section('Ride deletion');
  r = await _rest('DELETE', 'rides', token: a.token, query: {'id': 'eq.$r1'});
  _expect(
    'A deletes their ride that has bookings and messages',
    r.rows.length == 1,
    r.error,
  );
  if (r.rows.length == 1) _createdRides.remove(r1);

  r = await _rest(
    'GET',
    'bookings',
    token: b.token,
    query: {'select': 'id', 'ride_id': 'eq.$r1'},
  );
  _expect(
    'its bookings are gone',
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} left',
  );
  r = await _rest(
    'GET',
    'conversations',
    token: a.token,
    query: {'select': 'id', 'ride_id': 'eq.$r1'},
  );
  _expect(
    'its threads are gone',
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} left',
  );
  r = await _rest(
    'GET',
    'messages',
    token: c.token,
    query: {'select': 'id', 'conversation_id': 'eq.$cvC'},
  );
  _expect(
    'their messages are gone',
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} left',
  );

  // C publishes the search rides: A has published 6 by now, and the
  // limit is 10 a day per driver.
  await _searchChecks(c, b, run);
  await _hardeningChecks(a, b, c, publish, newRide, run);
  await _trustChecks(run);
  await _demoChecks(run);
}

// ── 13. Search: the app's filters, on the real backend ─────────────
// Five rides by A, three days ahead: two Tunis → Sousse at 09:00 (one with
// A/C and a large bag), Hammamet → Sfax at 19:00, a full one and a
// cancelled one. B searches with the filters RideService.searchRides sends;
// the description keeps the answers to this run's rides.
Future<void> _searchChecks(_Account a, _Account b, String run) async {
  _section('Search filters');
  final tag = 'RLS search $run';
  final day = _tunisDay(_now().add(const Duration(days: 3)));
  // Tunisia is UTC+1 all year.
  DateTime at(int hour) => DateTime.utc(
    day.year,
    day.month,
    day.day,
    hour,
  ).subtract(const Duration(hours: 1));
  Map<String, dynamic> body(
    String from,
    String fromGov,
    String to,
    String toGov,
    int hour, {
    int seats = 3,
    bool? ac,
    String? luggage,
  }) => {
    'driver_id': a.id,
    'departure': from.split('-').last,
    'destination': to.split('-').last,
    'origin_id': from,
    'origin_gov': fromGov,
    'destination_id': to,
    'destination_gov': toGov,
    'departure_at': at(hour).toIso8601String(),
    'price_tnd': 10,
    'seats_total': seats,
    'has_ac': ac,
    'luggage': luggage,
    'description': tag,
  };
  Future<String?> publish(Map<String, dynamic> row) async {
    final res = await _rest('POST', 'rides', token: a.token, body: row);
    final id = _createdId(res);
    if (id != null) _createdRides[id] = a;
    return id;
  }

  final s1 = await publish(
    body(
      'tn-tunis-tunis',
      'tn-tunis',
      'tn-sousse-sousse',
      'tn-sousse',
      9,
      ac: true,
      luggage: 'large',
    ),
  );
  final s2 = await publish(
    body(
      'tn-tunis-tunis',
      'tn-tunis',
      'tn-sousse-sousse',
      'tn-sousse',
      9,
      ac: false,
      luggage: 'small',
    ),
  );
  final s3 = await publish(
    body('tn-nabeul-hammamet', 'tn-nabeul', 'tn-sfax-sfax', 'tn-sfax', 19),
  );
  final s4 = await publish(
    body(
      'tn-tunis-tunis',
      'tn-tunis',
      'tn-sousse-sousse',
      'tn-sousse',
      10,
      seats: 1,
    ),
  );
  final s5 = await publish(
    body('tn-tunis-tunis', 'tn-tunis', 'tn-sousse-sousse', 'tn-sousse', 11),
  );
  _expect(
    'A publishes five rides with locality ids and preferences',
    s1 != null && s2 != null && s3 != null && s4 != null && s5 != null,
  );
  if (s1 == null || s2 == null || s3 == null || s4 == null || s5 == null) {
    return;
  }

  // s4 becomes full, s5 is cancelled.
  var r = await _rpc(
    'request_booking',
    token: b.token,
    params: {'p_ride_id': s4, 'p_seats': 1},
  );
  _expect('B asks for the last seat of s4', r.status < 300, r.error);
  r = await _rest(
    'GET',
    'bookings',
    token: a.token,
    query: {'select': 'id', 'ride_id': 'eq.$s4'},
  );
  final booking = r.rows.isEmpty ? null : (r.rows.first as Map)['id'];
  r = await _rpc(
    'accept_booking',
    token: a.token,
    params: {'p_booking_id': booking},
  );
  _expect('A accepts: s4 is full', r.status < 300, r.error);
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {'p_ride_id': s5, 'p_reason_code': 'schedule_change'},
  );
  _expect('A cancels s5', r.status < 300, r.error);

  final names = {s1: 's1', s2: 's2', s3: 's3', s4: 's4', s5: 's5'};
  Future<List<String>> search(Map<String, Object> filters) async {
    final res = await _rest(
      'GET',
      'rides_public',
      token: b.token,
      query: {
        'select': 'id',
        'status': 'eq.scheduled',
        'available_seats': 'gt.0',
        'description': 'eq.$tag',
        'order': 'departure_at.asc,id.asc',
        ...filters,
        // The app's "not yet left", plus any window from [filters].
        'departure_at': [
          'gt.${_now().toUtc().toIso8601String()}',
          ...(filters['departure_at'] as List<String>? ?? const <String>[]),
        ],
      },
    );
    return [for (final row in res.rows) names[(row as Map)['id']] ?? '?'];
  }

  bool same(List<String> got, List<String> want) =>
      got.length == want.length && got.toSet().containsAll(want);

  var got = await search({
    'origin_id': 'eq.tn-tunis-tunis',
    'destination_id': 'eq.tn-sousse-sousse',
  });
  _expect(
    'Tunis → Sousse: the full and the cancelled ride are left out',
    same(got, ['s1', 's2']),
    '$got',
  );
  got = await search({'origin_id': 'eq.tn-tunis-tunis', 'has_ac': 'eq.true'});
  _expect('A/C: only the ride with A/C', same(got, ['s1']), '$got');
  got = await search({'luggage': 'in.("medium","large")'});
  _expect(
    'a suitcase: only the ride that takes one',
    same(got, ['s1']),
    '$got',
  );
  got = await search({'origin_gov': 'eq.tn-nabeul'});
  _expect(
    'a governorate (Nabeul) finds its town (Hammamet)',
    same(got, ['s3']),
    '$got',
  );
  got = await search({'destination_gov': 'eq.tn-sousse'});
  _expect('a destination governorate', same(got, ['s1', 's2']), '$got');

  String w(String op, int hour) => '$op.${at(hour).toIso8601String()}';
  got = await search({
    'departure_at': [w('gte', 0), w('lt', 24)],
  });
  _expect(
    'the day, Tunisian midnight to midnight',
    same(got, ['s1', 's2', 's3']),
    '$got',
  );
  got = await search({
    'departure_at': [w('gte', 0), w('lt', 12)],
  });
  _expect('the morning of that day', same(got, ['s1', 's2']), '$got');
  got = await search({
    'departure_at': [w('gte', 18), w('lt', 24)],
  });
  _expect('the evening of that day', same(got, ['s3']), '$got');
  got = await search({
    'departure_at': [w('gte', 24), w('lt', 48)],
  });
  _expect('the next day has none of them', got.isEmpty, '$got');

  // Pages of one, by (departure, id): s1 and s2 leave at the same minute.
  final pages = <String>[];
  Map<String, dynamic>? last;
  for (var i = 0; i < 4; i++) {
    final cursor = last;
    final res = await _rest(
      'GET',
      'rides_public',
      token: b.token,
      query: {
        'select': 'id,departure_at',
        'status': 'eq.scheduled',
        'available_seats': 'gt.0',
        'description': 'eq.$tag',
        'departure_at': 'gt.${_now().toUtc().toIso8601String()}',
        'order': 'departure_at.asc,id.asc',
        'limit': '1',
        if (cursor != null)
          'or':
              '(departure_at.gt."${_iso(cursor['departure_at'])}",'
              'and(departure_at.eq."${_iso(cursor['departure_at'])}",'
              'id.gt.${cursor['id']}))',
      },
    );
    if (res.rows.isEmpty) break;
    last = res.rows.first as Map<String, dynamic>;
    pages.add(names[last['id']] ?? '?');
  }
  _expect(
    'pages of one never overlap or skip (same departure: by id)',
    pages.length == 3 && same(pages, ['s1', 's2', 's3']) && pages.last == 's3',
    '$pages',
  );
}

/// A timestamp from the database the way the app sends it back (UTC, ISO).
String _iso(Object? value) =>
    DateTime.parse('$value').toUtc().toIso8601String();

// ── Helpers ──────────────────────────────────────────────────────────────────

class _Account {
  _Account(this.id, this.email, this.name, this.token, this.password);
  final String id;
  final String email;
  final String name;
  String token;

  /// Kept in memory only, to sign in again before deleting the account.
  String password;
}

class _Res {
  _Res(this.status, this.body);
  final int status;
  final Object? body;

  List<dynamic> get rows => body is List ? body as List : const [];

  /// The object an RPC returned (one composite row), or an empty map.
  Map<String, dynamic> get map =>
      status == 200 && body is Map ? body as Map<String, dynamic> : const {};

  /// The Postgres SQLSTATE of an error (SS001, 42501...), or null.
  String? get code =>
      status >= 400 && body is Map ? (body as Map)['code'] as String? : null;

  /// Short error text: Postgres/PostgREST code and message, never data rows.
  String get error {
    final b = body;
    if (b is Map) {
      return 'HTTP $status ${b['code'] ?? ''} ${b['message'] ?? b['msg'] ?? ''}';
    }
    return 'HTTP $status';
  }
}

/// [query] values are a String, or a List of Strings for a column with
/// several filters (a departure window), as the app sends them.
Future<_Res> _rest(
  String method,
  String table, {
  String? token,
  Object? body,
  Map<String, Object>? query,
  String prefer = 'return=representation',
}) async {
  final request = http.Request(
    method,
    _base.replace(path: '/rest/v1/$table', queryParameters: query),
  );
  request.headers.addAll({
    'apikey': _key,
    if (token != null) 'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
    'Prefer': prefer,
  });
  if (body != null) request.body = jsonEncode(body);
  final response = await _client.send(request);
  final serverDate = response.headers['date'];
  if (serverDate != null) {
    try {
      _skew = HttpDate.parse(serverDate).difference(DateTime.now());
    } on HttpException {
      // keep the last known skew
    }
  }
  final text = await response.stream.bytesToString();
  Object? decoded;
  try {
    decoded = text.isEmpty ? null : jsonDecode(text);
  } on FormatException {
    decoded = text;
  }
  return _Res(response.statusCode, decoded);
}

/// Calls a database function the way supabase-flutter's `rpc()` does.
Future<_Res> _rpc(
  String function, {
  String? token,
  Map<String, Object?> params = const {},
}) => _rest('POST', 'rpc/$function', token: token, body: params);

/// [data] adds sign-up metadata (the app sends terms_version and
/// adult_confirmed; the first Play build sent only full_name).
Future<_Account?> _signUp(
  String label,
  String run, {
  Map<String, Object?> data = const {},
}) async {
  final email = 'sureseat-test-rls-$label-$run@example.com';
  final name = 'RLS Test ${label.toUpperCase()} $run';
  final password = _randomPassword();
  final response = await _client.post(
    _base.replace(path: '/auth/v1/signup'),
    headers: {'apikey': _key, 'Content-Type': 'application/json'},
    body: jsonEncode({
      'email': email,
      'password': password,
      'data': {'full_name': name, ...data},
    }),
  );
  final body = jsonDecode(response.body) as Map<String, dynamic>;
  final token = body['access_token'] as String?;
  final user = body['user'] as Map<String, dynamic>?;
  if (response.statusCode != 200 || token == null || user == null) {
    stdout.writeln(
      '  sign-up of $email failed: HTTP ${response.statusCode} '
      '${body['error_code'] ?? body['code'] ?? ''} '
      '${body['msg'] ?? body['message'] ?? body['error_description'] ?? ''}',
    );
    return null;
  }
  final acc = _Account(user['id'] as String, email, name, token, password);
  _accounts.add(acc);
  return acc;
}

String? _createdId(_Res r) =>
    r.status == 201 && r.rows.isNotEmpty ? r.rows.first['id'] as String? : null;

Future<String?> _profileName(_Account viewer, String userId) async {
  final r = await _rest(
    'GET',
    'users',
    token: viewer.token,
    query: {'select': 'full_name', 'id': 'eq.$userId'},
  );
  return r.rows.isEmpty ? null : r.rows.first['full_name'] as String?;
}

Future<String?> _rideField(_Account viewer, String rideId, String field) async {
  final r = await _rest(
    'GET',
    'rides',
    token: viewer.token,
    query: {'select': field, 'id': 'eq.$rideId'},
  );
  return r.rows.isEmpty ? null : '${r.rows.first[field]}';
}

Future<String?> _bookingStatus(_Account viewer, String bookingId) async {
  final r = await _rest(
    'GET',
    'bookings',
    token: viewer.token,
    query: {'select': 'status', 'id': 'eq.$bookingId'},
  );
  return r.rows.isEmpty ? null : r.rows.first['status'] as String?;
}

void _section(String title) => stdout.writeln('\n$title');

/// A check that could not run (named in the summary; not a pass).
void _skip(String name, String why) {
  _skipped.add(name);
  stdout.writeln('  SKIP  $name  ($why)');
}

/// A call to the Storage API, as supabase-flutter makes it. A download's
/// body is its bytes; any other body is decoded JSON.
Future<_Res> _storage(
  String method,
  String path, {
  String? token,
  List<int>? bytes,
  String contentType = 'image/png',
  Object? json,
  Map<String, String> headers = const {},
}) async {
  final request = http.Request(
    method,
    _base.replace(path: '/storage/v1/$path'),
  );
  request.headers.addAll({
    'apikey': _key,
    if (token != null) 'Authorization': 'Bearer $token',
    ...headers,
  });
  if (bytes != null) {
    request.headers['Content-Type'] = contentType;
    request.bodyBytes = bytes;
  } else if (json != null) {
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(json);
  }
  final response = await _client.send(request);
  final raw = await response.stream.toBytes();
  final type = response.headers['content-type'] ?? '';
  Object? body = raw;
  if (type.contains('json')) {
    try {
      body = jsonDecode(utf8.decode(raw));
    } on FormatException {
      body = raw;
    }
  }
  return _Res(response.statusCode, body);
}

bool _sameBytes(Object? body, List<int> expected) {
  if (body is! List<int> || body.length != expected.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (body[i] != expected[i]) return false;
  }
  return true;
}

/// A 1×1 transparent PNG; with [extra] zero bytes after it, a different
/// file of the same type.
List<int> _png([int extra = 0]) => [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
  ...List.filled(extra, 0),
];

void _expect(String name, bool ok, [String detail = '']) {
  if (ok) {
    _passed++;
    stdout.writeln('  PASS  $name');
  } else {
    _failures.add(name);
    stdout.writeln('  FAIL  $name${detail.isEmpty ? '' : '  ($detail)'}');
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String _randomPassword() {
  const chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = Random.secure();
  final body = List.generate(
    20,
    (_) => chars[rnd.nextInt(chars.length)],
  ).join();
  return '${body}aA9!';
}

// ── 14–17. Migration 0006: private phone, limits, export, deletion ────────
Future<void> _hardeningChecks(
  _Account a,
  _Account b,
  _Account c,
  Future<String?> Function(Map<String, dynamic>) publish,
  Map<String, dynamic> Function(_Account, int, {DateTime? at}) newRide,
  String run,
) async {
  _section('Private phone (0006)');
  var r = await _rest(
    'POST',
    'user_contacts',
    token: a.token,
    body: {'user_id': a.id, 'phone': '+21622000111'},
  );
  _expect('A saves a phone number privately', r.status == 201, r.error);
  r = await _rest(
    'POST',
    'user_contacts',
    token: c.token,
    body: {'user_id': c.id, 'phone': '+21612000111'},
  );
  _expect(
    'a number that is not a Tunisian mobile is refused',
    r.code == '23514',
    r.error,
  );
  r = await _rest(
    'POST',
    'user_contacts',
    token: b.token,
    body: {'user_id': a.id, 'phone': '+21622000999'},
  );
  _expect('B cannot save a number as A', r.status == 403, r.error);
  // The Play build saves the phone with the profile.
  r = await _rest(
    'PATCH',
    'users',
    token: b.token,
    query: {'id': 'eq.${b.id}'},
    body: {'phone_number': '55 123 456'},
  );
  _expect(
    "the Play build's profile save leaves users.phone_number empty",
    r.status == 200 &&
        r.rows.length == 1 &&
        r.rows.first['phone_number'] == null,
    r.error,
  );
  r = await _rest(
    'GET',
    'user_contacts',
    token: b.token,
    query: {'select': 'user_id,phone'},
  );
  _expect(
    "...and the number lands in B's private row, as +216",
    r.rows.length == 1 &&
        r.rows.first['user_id'] == b.id &&
        r.rows.first['phone'] == '+21655123456',
    '${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'user_contacts',
    token: c.token,
    query: {'select': 'user_id'},
  );
  _expect(
    "nobody reads someone else's number",
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'users',
    token: c.token,
    query: {'select': 'id', 'phone_number': 'not.is.null'},
  );
  _expect(
    'no profile shows a phone number',
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );

  final rc = await publish(newRide(a, 2));
  _expect('A publishes a ride for the phone checks', rc != null);
  if (rc == null) return;
  Future<List<String>> phones(_Account who) async {
    final res = await _rpc(
      'ride_contacts',
      token: who.token,
      params: {'p_ride_id': rc},
    );
    return [for (final row in res.rows) row['phone'] as String];
  }

  r = await _rpc('request_booking', token: b.token, params: {'p_ride_id': rc});
  final bk = r.status == 200 ? r.map['id'] as String? : null;
  _expect('B requests a seat', bk != null, r.error);
  _expect(
    'before acceptance, neither side sees a phone',
    (await phones(b)).isEmpty && (await phones(a)).isEmpty,
  );
  if (bk != null) {
    r = await _rpc(
      'accept_booking',
      token: a.token,
      params: {'p_booking_id': bk},
    );
    _expect('A accepts', r.status == 200, r.error);
    final bSees = await phones(b), aSees = await phones(a);
    _expect(
      "the accepted passenger sees the driver's phone",
      bSees.length == 1 && bSees.first == '+21622000111',
      '${bSees.length} phones',
    );
    _expect(
      "the driver sees the accepted passenger's phone",
      aSees.length == 1 && aSees.first == '+21655123456',
      '${aSees.length} phones',
    );
    _expect('an outsider sees no phone', (await phones(c)).isEmpty);
  }

  _section('Limits and lengths (0006)');
  r = await _rest(
    'POST',
    'conversations',
    token: b.token,
    body: {'ride_id': rc, 'passenger_id': b.id},
  );
  final cv = _createdId(r);
  _expect('B opens a thread with A', cv != null, r.error);
  if (cv != null) {
    Future<_Res> say(String text) => _rest(
      'POST',
      'messages',
      token: b.token,
      body: {'conversation_id': cv, 'sender_id': b.id, 'content': text},
    );
    r = await say('x' * 1001);
    _expect(
      'a message over 1000 characters is refused',
      r.code == '23514',
      r.error,
    );
    r = await say('   ');
    _expect('an empty message is refused', r.code == '23514', r.error);
    // 30 messages a minute per sender: B's earlier messages may still count.
    var sent = 0;
    _Res? refused;
    for (var i = 0; i < 31; i++) {
      r = await say('RLS limit $i');
      if (r.status == 201) {
        sent++;
      } else {
        refused = r;
        break;
      }
    }
    _expect(
      'within a minute, message 31 is refused (SS006)',
      sent >= 1 && sent <= 30 && refused?.code == 'SS006',
      'sent $sent, then ${refused?.error ?? 'nothing refused'}',
    );
  }
  r = await _rest(
    'PATCH',
    'rides',
    token: a.token,
    query: {'id': 'eq.$rc'},
    body: {'description': 'x' * 501},
  );
  _expect(
    'a description over 500 characters is refused',
    r.code == '23514',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'users',
    token: b.token,
    query: {'id': 'eq.${b.id}'},
    body: {'full_name': 'x' * 81},
  );
  _expect('a name over 80 characters is refused', r.code == '23514', r.error);
  r = await _rpc(
    'cancel_ride',
    token: a.token,
    params: {'p_ride_id': rc, 'p_reason_code': 'schedule_change'},
  );
  _expect('A cancels the ride', r.status == 200, r.error);
  _expect(
    'once the ride is cancelled, the phones are hidden again',
    (await phones(b)).isEmpty && (await phones(a)).isEmpty,
  );

  _section('Data export (0006)');
  r = await _rpc('export_my_data', token: b.token);
  final ex = r.map;
  _expect(
    "B's export holds the account, profile, phone, bookings and messages",
    (ex['account'] as Map?)?['email'] == b.email &&
        (ex['profile'] as Map?)?['id'] == b.id &&
        (ex['phone'] as Map?)?['phone'] == '+21655123456' &&
        ((ex['bookings'] as List?)?.isNotEmpty ?? false) &&
        ((ex['messages_sent'] as List?)?.isNotEmpty ?? false),
    r.status == 200 ? 'keys ${ex.keys.toList()}' : r.error,
  );
  final text = jsonEncode(ex);
  _expect(
    "B's export holds nobody else's email or phone",
    !text.contains(a.email) &&
        !text.contains(c.email) &&
        !text.contains('+21622000111'),
  );
  r = await _rpc('export_my_data');
  _expect(
    'logged out, there is nothing to export',
    r.status == 401 || r.status == 403,
    r.error,
  );

  _section('Account deletion (0006)');
  final d = await _signUp('d', run);
  _expect('D signs up', d != null);
  if (d == null) return;
  // D drives a ride B is accepted on, and is accepted on a ride of A's.
  r = await _rest('POST', 'rides', token: d.token, body: newRide(d, 2));
  final rd = _createdId(r);
  _expect('D publishes a ride', rd != null, r.error);
  final re = await publish(newRide(a, 2));
  _expect('A publishes a ride D will book', re != null);
  if (rd == null || re == null) return;
  r = await _rpc('request_booking', token: b.token, params: {'p_ride_id': rd});
  final bd = r.status == 200 ? r.map['id'] as String? : null;
  if (bd != null) {
    r = await _rpc(
      'accept_booking',
      token: d.token,
      params: {'p_booking_id': bd},
    );
  }
  _expect("B is accepted on D's ride", bd != null && r.status == 200, r.error);
  r = await _rpc('request_booking', token: d.token, params: {'p_ride_id': re});
  final de = r.status == 200 ? r.map['id'] as String? : null;
  if (de != null) {
    r = await _rpc(
      'accept_booking',
      token: a.token,
      params: {'p_booking_id': de},
    );
  }
  _expect(
    "D is accepted on A's ride (1 seat of 2 left)",
    de != null && await _rideField(a, re, 'available_seats') == '1',
    r.error,
  );
  r = await _rest(
    'POST',
    'conversations',
    token: d.token,
    body: {'ride_id': re, 'passenger_id': d.id},
  );
  final cvD = _createdId(r);
  if (cvD != null) {
    r = await _rest(
      'POST',
      'messages',
      token: d.token,
      body: {
        'conversation_id': cvD,
        'sender_id': d.id,
        'content': 'RLS deletion $run',
      },
    );
  }
  _expect('D writes to A', cvD != null && r.status == 201, r.error);

  r = await _rpc('delete_my_account', token: d.token);
  _expect(
    'D deletes their account (signed in moments ago)',
    r.status < 300,
    r.error,
  );
  if (r.status < 300) _accounts.remove(d);

  _expect("D's profile is gone", await _profileName(a, d.id) == null);
  if (bd != null) {
    r = await _rest(
      'GET',
      'bookings',
      token: b.token,
      query: {'select': 'status,cancel_reason_code', 'id': 'eq.$bd'},
    );
    _expect(
      "B's booking on D's ride is cancelled: account_deleted",
      r.rows.length == 1 &&
          r.rows.first['status'] == 'cancelled' &&
          r.rows.first['cancel_reason_code'] == 'account_deleted',
      '${r.rows}',
    );
  }
  r = await _rest(
    'GET',
    'rides_public',
    token: b.token,
    query: {
      'select': 'driver_id,driver_name,status,description',
      'id': 'eq.$rd',
    },
  );
  _expect(
    "B still sees D's ride, cancelled, with no driver or text",
    r.rows.length == 1 &&
        r.rows.first['driver_id'] == null &&
        r.rows.first['driver_name'] == null &&
        r.rows.first['description'] == null &&
        r.rows.first['status'] == 'cancelled',
    '${r.rows}',
  );
  r = await _rest(
    'POST',
    'conversations',
    token: b.token,
    body: {'ride_id': rd, 'passenger_id': b.id},
  );
  _expect(
    'nobody can start a thread on a ride without a driver',
    r.status == 403,
    r.error,
  );
  r = await _rpc('request_booking', token: c.token, params: {'p_ride_id': rd});
  _expect(
    'nobody can book a ride without a driver',
    r.code == 'SS002',
    r.error,
  );
  _expect(
    "D's accepted seat on A's ride is free again",
    await _rideField(a, re, 'available_seats') == '2',
  );
  r = await _rest(
    'GET',
    'bookings',
    token: a.token,
    query: {'select': 'id', 'ride_id': 'eq.$re'},
  );
  _expect(
    "D's booking on A's ride is gone",
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} left',
  );
  if (cvD != null) {
    r = await _rest(
      'GET',
      'messages',
      token: a.token,
      query: {'select': 'id', 'conversation_id': 'eq.$cvD'},
    );
    _expect(
      "D's thread and messages are gone",
      r.status == 200 && r.rows.isEmpty,
      '${r.rows.length} left',
    );
  }
}

/// Deletes [acc] with delete_my_account, signing in again first if the
/// server asks for a recent sign-in (SS007). True when it is gone.
Future<bool> _deleteAccount(_Account acc) async {
  var r = await _rpc('delete_my_account', token: acc.token);
  if (r.code == 'SS007' || r.status == 401) {
    final response = await _client.post(
      _base.replace(
        path: '/auth/v1/token',
        queryParameters: {'grant_type': 'password'},
      ),
      headers: {'apikey': _key, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': acc.email, 'password': acc.password}),
    );
    final token =
        (jsonDecode(response.body) as Map<String, dynamic>)['access_token'];
    if (token is String) {
      acc.token = token;
      r = await _rpc('delete_my_account', token: acc.token);
    }
  }
  if (r.status >= 300) stdout.writeln('  deleting ${acc.email}: ${r.error}');
  return r.status < 300;
}

// ── 18–25. Migration 0007: account record, profile fields, plate, photos,
// blocks, export, reports, bans ───────────────────────────────────────────
// Fresh accounts, so the limits used by the sections above don't carry
// over: F drives, G books F's ride (signed up like the Play build, without
// terms), H gets blocked, X gets banned (0008's test hook).
Future<void> _trustChecks(String run) async {
  const terms = {'terms_version': '2026-11', 'adult_confirmed': true};
  _section('Account record and profile fields (0007)');
  final f = await _signUp('f', run, data: terms);
  final g = await _signUp('g', run);
  final h = await _signUp('h', run, data: terms);
  _expect(
    'three more test accounts signed up',
    f != null && g != null && h != null,
  );
  if (f == null || g == null || h == null) return;

  var r = await _rpc('test_delete_my_reports', token: f.token);
  _hooks = r.status == 200;
  if (!_hooks) {
    stdout.writeln(
      '  (0008 test hooks not found, ${r.error}: '
      'the report and ban checks are skipped)',
    );
  }

  Future<Map<String, dynamic>?> record(_Account who, String userId) async {
    final res = await _rest(
      'GET',
      'user_account',
      token: who.token,
      query: {'select': '*', 'user_id': 'eq.$userId'},
    );
    return res.rows.isEmpty ? null : res.rows.first as Map<String, dynamic>;
  }

  final fRecord = await record(f, f.id);
  _expect(
    "the app's sign-up stores the terms version and the 18+ answer",
    fRecord != null &&
        fRecord['terms_version'] == '2026-11' &&
        fRecord['terms_accepted_at'] != null &&
        fRecord['adult_confirmed_at'] != null &&
        fRecord['banned_at'] == null,
  );
  final gRecord = await record(g, g.id);
  _expect(
    "the Play build's sign-up gets a record without terms",
    gRecord != null &&
        gRecord['terms_version'] == null &&
        gRecord['adult_confirmed_at'] == null,
  );
  _expect("nobody reads someone else's record", await record(g, f.id) == null);
  r = await _rest(
    'PATCH',
    'user_account',
    token: f.token,
    query: {'user_id': 'eq.${f.id}'},
    body: {'terms_version': '9999'},
  );
  _expect(
    'a user cannot change their own record',
    r.status == 401 || r.status == 403,
    r.error,
  );
  r = await _rest(
    'POST',
    'user_account',
    token: g.token,
    body: {'user_id': g.id, 'terms_version': '2026-11'},
  );
  _expect(
    'a user cannot write a record',
    r.status == 401 || r.status == 403,
    r.error,
  );

  r = await _rest(
    'PATCH',
    'users',
    token: f.token,
    query: {'id': 'eq.${f.id}'},
    body: {
      'bio': 'Driver $run',
      'vehicle_model': 'Peugeot 208',
      'vehicle_colour': 'Grise',
    },
  );
  _expect(
    'F fills in a bio, a car model and colour',
    r.status == 200 && r.rows.length == 1,
    r.error,
  );
  r = await _rest(
    'GET',
    'users',
    token: g.token,
    query: {'select': 'bio,vehicle_model,vehicle_colour', 'id': 'eq.${f.id}'},
  );
  _expect(
    'other users see them',
    r.rows.length == 1 &&
        r.rows.first['bio'] == 'Driver $run' &&
        r.rows.first['vehicle_model'] == 'Peugeot 208' &&
        r.rows.first['vehicle_colour'] == 'Grise',
    r.error,
  );
  r = await _rest(
    'PATCH',
    'users',
    token: f.token,
    query: {'id': 'eq.${f.id}'},
    body: {'bio': 'x' * 301},
  );
  _expect('a bio over 300 characters is refused', r.code == '23514', r.error);
  r = await _rest(
    'PATCH',
    'users',
    token: g.token,
    query: {'id': 'eq.${f.id}'},
    body: {'bio': 'not mine'},
  );
  _expect(
    "nobody edits someone else's profile",
    r.status == 200 && r.rows.isEmpty,
    r.error,
  );

  // ── Private plate ─────────────────────────────────────────────────────────
  _section('Private plate (0007)');
  Map<String, dynamic> rideBody(_Account driver, int seats) => {
    'driver_id': driver.id,
    'departure': 'Sousse',
    'destination': 'Sfax',
    'departure_at': _now()
        .add(const Duration(days: 2))
        .toUtc()
        .toIso8601String(),
    'price_tnd': 12.5,
    'seats_total': seats,
    'description': 'RLS check $run',
  };
  Future<String?> rideAs(_Account driver, {int seats = 3}) async {
    final res = await _rest(
      'POST',
      'rides',
      token: driver.token,
      body: rideBody(driver, seats),
    );
    final id = _createdId(res);
    if (id != null) _createdRides[id] = driver;
    return id;
  }

  Future<String?> plate(_Account who, String ride) async {
    final res = await _rpc(
      'ride_driver_plate',
      token: who.token,
      params: {'p_ride_id': ride},
    );
    return res.status == 200 && res.body is String ? res.body as String : null;
  }

  r = await _rest(
    'POST',
    'vehicle_plates',
    token: f.token,
    body: {'user_id': f.id, 'plate': '123 TU 4567'},
  );
  _expect('F saves a plate privately', r.status == 201, r.error);
  r = await _rest(
    'POST',
    'vehicle_plates',
    token: g.token,
    body: {'user_id': f.id, 'plate': '1 TU 1'},
  );
  _expect('nobody saves a plate as someone else', r.status == 403, r.error);
  r = await _rest(
    'GET',
    'vehicle_plates',
    token: g.token,
    query: {'select': 'plate'},
  );
  _expect(
    "nobody reads someone else's plate",
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );
  final rf = await rideAs(f);
  _expect('F publishes a ride', rf != null);
  if (rf == null) return;
  _expect(
    'before acceptance, a passenger sees no plate',
    await plate(g, rf) == null,
  );
  r = await _rpc('request_booking', token: g.token, params: {'p_ride_id': rf});
  final gBooking = r.status == 200 ? r.map['id'] as String? : null;
  if (gBooking != null) {
    r = await _rpc(
      'accept_booking',
      token: f.token,
      params: {'p_booking_id': gBooking},
    );
  }
  _expect(
    "G is accepted on F's ride",
    gBooking != null && r.status == 200,
    r.error,
  );
  _expect(
    "the accepted passenger sees the driver's plate",
    await plate(g, rf) == '123 TU 4567',
  );
  _expect('an outsider sees no plate', await plate(h, rf) == null);

  // ── Photos (bucket and policies made in the dashboard) ────────────────────
  _section('Profile photos (Storage)');
  final fPath = '${f.id}/rls-$run.png';
  r = await _storage(
    'POST',
    'object/avatars/$fPath',
    token: f.token,
    bytes: _png(),
  );
  final uploaded = r.status == 200;
  _expect('F uploads a photo to their own folder', uploaded, r.error);
  if (uploaded) {
    _storageFiles.add((f, fPath));
    r = await _storage(
      'GET',
      'object/authenticated/avatars/$fPath',
      token: f.token,
    );
    _expect(
      'F reads it back',
      r.status == 200 && _sameBytes(r.body, _png()),
      'HTTP ${r.status}',
    );
    r = await _storage('GET', 'object/public/avatars/$fPath');
    _expect(
      'anyone with its link sees it (public bucket, by design)',
      r.status == 200,
      'HTTP ${r.status}',
    );

    r = await _storage(
      'POST',
      'object/list/avatars',
      token: g.token,
      json: {'prefix': f.id, 'limit': 100, 'offset': 0},
    );
    _expect(
      "G cannot list F's folder",
      r.status == 200 && r.rows.isEmpty,
      '${r.error}, ${r.rows.length} items',
    );
    // A public bucket serves a file to whoever has its path, through every
    // download endpoint: other users are meant to see a profile photo. The
    // select policy only stops listing (above); writes are what must fail.
    r = await _storage(
      'GET',
      'object/authenticated/avatars/$fPath',
      token: g.token,
    );
    _expect(
      "G sees F's photo when given its path (public bucket, by design)",
      r.status == 200 && _sameBytes(r.body, _png()),
      'HTTP ${r.status}',
    );
    final intruder = '${f.id}/intruder-$run.png';
    r = await _storage(
      'POST',
      'object/avatars/$intruder',
      token: g.token,
      bytes: _png(),
    );
    _expect("G cannot upload to F's folder", r.status >= 400, r.error);
    if (r.status < 300) _storageFiles.add((f, intruder));
    r = await _storage(
      'POST',
      'object/avatars/$fPath',
      token: g.token,
      bytes: _png(8),
      headers: {'x-upsert': 'true'},
    );
    _expect(
      "G cannot overwrite F's file (upload with upsert)",
      r.status >= 400,
      r.error,
    );
    r = await _storage(
      'PUT',
      'object/avatars/$fPath',
      token: g.token,
      bytes: _png(8),
    );
    _expect("G cannot overwrite F's file (update)", r.status >= 400, r.error);
    final moved = '${g.id}/moved-$run.png';
    r = await _storage(
      'POST',
      'object/move',
      token: g.token,
      json: {
        'bucketId': 'avatars',
        'sourceKey': fPath,
        'destinationKey': moved,
      },
    );
    _expect(
      "G cannot move F's file into their own folder",
      r.status >= 400,
      r.error,
    );
    if (r.status < 300) _storageFiles.add((g, moved));
    final copied = '${g.id}/copied-$run.png';
    r = await _storage(
      'POST',
      'object/copy',
      token: g.token,
      json: {
        'bucketId': 'avatars',
        'sourceKey': fPath,
        'destinationKey': copied,
      },
    );
    _expect(
      "G cannot copy F's file into their own folder",
      r.status >= 400,
      r.error,
    );
    if (r.status < 300) _storageFiles.add((g, copied));
    r = await _storage(
      'DELETE',
      'object/avatars',
      token: g.token,
      json: {
        'prefixes': [fPath],
      },
    );
    _expect(
      "G's delete of F's file removes nothing",
      r.status >= 400 || r.rows.isEmpty,
      '${r.error}, ${r.rows.length}',
    );
    r = await _storage(
      'GET',
      'object/authenticated/avatars/$fPath',
      token: f.token,
    );
    _expect(
      "F's file is still there, unchanged",
      r.status == 200 && _sameBytes(r.body, _png()),
      'HTTP ${r.status}',
    );

    final outside = 'rls-$run.png';
    r = await _storage(
      'POST',
      'object/avatars/$outside',
      token: f.token,
      bytes: _png(),
    );
    _expect('nobody uploads outside a user folder', r.status >= 400, r.error);
    if (r.status < 300) _storageFiles.add((f, outside));
    final note = '${f.id}/note-$run.txt';
    r = await _storage(
      'POST',
      'object/avatars/$note',
      token: f.token,
      bytes: utf8.encode('not an image'),
      contentType: 'text/plain',
    );
    _expect(
      'a file that is not JPEG, PNG or WebP is refused',
      r.status >= 400,
      r.error,
    );
    if (r.status < 300) _storageFiles.add((f, note));
    final big = '${f.id}/big-$run.png';
    r = await _storage(
      'POST',
      'object/avatars/$big',
      token: f.token,
      bytes: _png(2 * 1024 * 1024),
    );
    _expect('a photo over 2 MB is refused', r.status >= 400, r.error);
    if (r.status < 300) _storageFiles.add((f, big));
    r = await _storage(
      'POST',
      'object/avatars/$fPath',
      token: f.token,
      bytes: _png(8),
      headers: {'x-upsert': 'true'},
    );
    _expect('F replaces their own photo', r.status == 200, r.error);
  }

  // ── Blocks ────────────────────────────────────────────────────────────────
  _section('Blocks (0007)');
  // Before the block: H asks for a seat on F's ride and writes to F.
  r = await _rpc('request_booking', token: h.token, params: {'p_ride_id': rf});
  final hBooking = r.status == 200 ? r.map['id'] as String? : null;
  _expect("H requests a seat on F's ride", hBooking != null, r.error);
  r = await _rest(
    'POST',
    'conversations',
    token: h.token,
    body: {'ride_id': rf, 'passenger_id': h.id},
  );
  final hThread = _createdId(r);
  _expect('H opens a thread with F', hThread != null, r.error);
  final rf2 = await rideAs(f);
  final rh = await rideAs(h, seats: 2);
  _expect('F and H publish another ride each', rf2 != null && rh != null);

  r = await _rest('POST', 'blocks', token: f.token, body: {'blocked_id': h.id});
  _expect('F blocks H', r.status == 201, r.error);
  r = await _rest(
    'GET',
    'blocks',
    token: h.token,
    query: {'select': 'blocker_id'},
  );
  _expect(
    'H cannot see that they are blocked',
    r.status == 200 && r.rows.isEmpty,
    '${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'blocks',
    token: f.token,
    query: {'select': 'blocked_id'},
  );
  _expect(
    'F sees their block',
    r.rows.length == 1 && r.rows.first['blocked_id'] == h.id,
    r.error,
  );
  if (hBooking != null) {
    r = await _rpc(
      'accept_booking',
      token: f.token,
      params: {'p_booking_id': hBooking},
    );
    _expect(
      "F cannot accept H's earlier request (SS002, like any unbookable ride)",
      r.code == 'SS002',
      r.error,
    );
  }
  if (rf2 != null) {
    r = await _rpc(
      'request_booking',
      token: h.token,
      params: {'p_ride_id': rf2},
    );
    _expect(
      "H cannot request a seat on F's other ride (SS002)",
      r.code == 'SS002',
      r.error,
    );
    r = await _rest(
      'POST',
      'conversations',
      token: h.token,
      body: {'ride_id': rf2, 'passenger_id': h.id},
    );
    _expect(
      'H cannot start a thread with F (42501)',
      r.code == '42501',
      r.error,
    );
  }
  if (hThread != null) {
    r = await _rest(
      'POST',
      'messages',
      token: h.token,
      body: {
        'conversation_id': hThread,
        'sender_id': h.id,
        'content': 'blocked $run',
      },
    );
    _expect(
      'H cannot write in their earlier thread with F',
      r.code == '42501',
      r.error,
    );
    r = await _rest(
      'POST',
      'messages',
      token: f.token,
      body: {
        'conversation_id': hThread,
        'sender_id': f.id,
        'content': 'blocker $run',
      },
    );
    _expect('F cannot write to H either', r.code == '42501', r.error);
  }
  if (rh != null) {
    r = await _rpc(
      'request_booking',
      token: f.token,
      params: {'p_ride_id': rh},
    );
    _expect(
      "the block cuts both ways: F cannot book H's ride",
      r.code == 'SS002',
      r.error,
    );
  }
  r = await _rest(
    'POST',
    'blocks',
    token: h.token,
    body: {'blocker_id': f.id, 'blocked_id': g.id},
  );
  _expect("nobody blocks in someone else's name", r.status == 403, r.error);
  r = await _rest('POST', 'blocks', token: g.token, body: {'blocked_id': g.id});
  _expect('nobody blocks themselves', r.code == '23514', r.error);

  // An accepted passenger who blocks the driver: phones and plate hidden.
  await _rest(
    'POST',
    'user_contacts',
    token: f.token,
    body: {'user_id': f.id, 'phone': '+21622000333'},
  );
  await _rest(
    'POST',
    'user_contacts',
    token: g.token,
    body: {'user_id': g.id, 'phone': '+21655000333'},
  );
  Future<int> phonesSeen(_Account who) async => (await _rpc(
    'ride_contacts',
    token: who.token,
    params: {'p_ride_id': rf},
  )).rows.length;
  _expect(
    "before a block, G and F see each other's phone",
    await phonesSeen(g) == 1 && await phonesSeen(f) == 1,
  );
  r = await _rest('POST', 'blocks', token: g.token, body: {'blocked_id': f.id});
  _expect('G, accepted on F\'s ride, blocks F', r.status == 201, r.error);
  _expect(
    "then neither sees the other's phone",
    await phonesSeen(g) == 0 && await phonesSeen(f) == 0,
  );
  _expect("...and G no longer sees F's plate", await plate(g, rf) == null);
  r = await _rest(
    'DELETE',
    'blocks',
    token: g.token,
    query: {'blocked_id': 'eq.${f.id}'},
  );
  _expect('G unblocks F', r.status == 200 && r.rows.length == 1, r.error);
  _expect(
    'phone and plate are back',
    await phonesSeen(g) == 1 && await plate(g, rf) == '123 TU 4567',
  );

  // ── Export, format 2 ──────────────────────────────────────────────────────
  _section('Data export, format 2 (0007)');
  r = await _rpc('export_my_data', token: f.token);
  final ex = r.map;
  _expect(
    "F's export has the account record, the plate and the block",
    ex['format'] == 'sureseat-export-2' &&
        (ex['account_record'] as Map?)?['terms_version'] == '2026-11' &&
        (ex['vehicle_plate'] as Map?)?['plate'] == '123 TU 4567' &&
        (ex['blocked_users'] as List?)?.length == 1 &&
        ex['reports_made'] is List,
    r.error,
  );
  _expect(
    "...and nobody else's plate or phone",
    !jsonEncode(ex).contains('+21655000333'),
  );

  // ── Reports ───────────────────────────────────────────────────────────────
  _section('Reports (0007)');
  if (!_hooks) {
    _skip(
      'reports: file, read own, refusals, 10 a day',
      'needs 0008 so the run can delete its reports',
    );
  } else {
    r = await _rest(
      'POST',
      'conversations',
      token: g.token,
      body: {'ride_id': rf, 'passenger_id': g.id},
    );
    final gThread = _createdId(r);
    String? fMessage;
    if (gThread != null) {
      r = await _rest(
        'POST',
        'messages',
        token: f.token,
        body: {
          'conversation_id': gThread,
          'sender_id': f.id,
          'content': 'Report me $run',
        },
      );
      fMessage = _createdId(r);
    }
    _expect('F writes to G (a message to report)', fMessage != null, r.error);
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {
        'reported_user_id': f.id,
        'ride_id': rf,
        'reason': 'no_show',
        'details': 'RLS check $run',
      },
    );
    _expect('G reports F about the ride', r.status == 201, r.error);
    if (fMessage != null) {
      r = await _rest(
        'POST',
        'reports',
        token: g.token,
        body: {
          'reported_user_id': f.id,
          'message_id': fMessage,
          'reason': 'harassment',
        },
      );
      _expect(
        "G reports F's message; its text is kept with the report",
        r.status == 201 &&
            r.rows.isNotEmpty &&
            r.rows.first['message_excerpt'] == 'Report me $run',
        r.error,
      );
      r = await _rest(
        'POST',
        'reports',
        token: h.token,
        body: {'message_id': fMessage, 'reason': 'spam'},
      );
      _expect(
        'nobody reports a message they cannot see',
        r.status == 403,
        r.error,
      );
    }
    r = await _rest('GET', 'reports', token: f.token, query: {'select': 'id'});
    _expect(
      'the reported user cannot read the reports',
      r.status == 200 && r.rows.isEmpty,
      '${r.rows.length} rows',
    );
    r = await _rest(
      'GET',
      'reports',
      token: g.token,
      query: {'select': 'id,status'},
    );
    final filed = r.rows.length;
    _expect(
      'G reads their own reports, open',
      filed == 2 && r.rows.every((x) => x['status'] == 'open'),
      '$filed rows',
    );
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {'reported_user_id': g.id, 'reason': 'spam'},
    );
    _expect('nobody reports themselves', r.status == 403, r.error);
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {'reason': 'spam', 'details': 'no target'},
    );
    _expect(
      'a report needs a user, a ride or a message',
      r.status == 403,
      r.error,
    );
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {'reported_user_id': f.id, 'reason': 'spam', 'status': 'actioned'},
    );
    _expect(
      'a reporter cannot set the moderation status',
      r.status == 403,
      r.error,
    );
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {'reported_user_id': f.id, 'reason': 'rude'},
    );
    _expect('an unknown reason is refused', r.code == '23514', r.error);
    r = await _rest(
      'PATCH',
      'reports',
      token: g.token,
      query: {'reporter_id': 'eq.${g.id}'},
      body: {'status': 'dismissed'},
    );
    _expect(
      'a reporter cannot change a report',
      r.status == 401 || r.status == 403,
      r.error,
    );
    r = await _rest(
      'DELETE',
      'reports',
      token: g.token,
      query: {'reporter_id': 'eq.${g.id}'},
    );
    _expect('...or delete one', r.status == 401 || r.status == 403, r.error);
    var count = filed;
    var last = r;
    while (count < 10) {
      last = await _rest(
        'POST',
        'reports',
        token: g.token,
        body: {
          'reported_user_id': f.id,
          'reason': 'other',
          'details': 'limit $count',
        },
      );
      if (last.status != 201) break;
      count++;
    }
    _expect('G files 10 reports in a day', count == 10, last.error);
    r = await _rest(
      'POST',
      'reports',
      token: g.token,
      body: {'reported_user_id': f.id, 'reason': 'other'},
    );
    _expect('the 11th is refused (SS006)', r.code == 'SS006', r.error);
    r = await _rpc('export_my_data', token: g.token);
    _expect(
      "G's export lists the 10 reports",
      (r.map['reports_made'] as List?)?.length == 10,
      r.error,
    );
    r = await _rpc('test_delete_my_reports', token: g.token);
    _expect(
      'the run withdraws its reports (0008 test hook)',
      r.status == 200 && r.body == 10,
      r.error,
    );
  }

  // ── Bans ──────────────────────────────────────────────────────────────────
  _section('Bans (0007)');
  if (!_hooks) {
    _skip(
      'bans: no writes, no upload; cancel, export, delete still work',
      'needs 0008 to ban a test account',
    );
    return;
  }
  final x = await _signUp('x', run, data: terms);
  _expect('X signs up', x != null);
  if (x == null) return;
  // Before the ban: a ride with G's request on it, an accepted seat on F's
  // ride, a thread, a phone and a photo.
  final rx = await rideAs(x, seats: 2);
  final rg = await rideAs(g, seats: 2);
  r = await _rpc('request_booking', token: g.token, params: {'p_ride_id': rx});
  final gOnX = r.status == 200 ? r.map['id'] as String? : null;
  String? xOnF;
  if (rf2 != null) {
    r = await _rpc(
      'request_booking',
      token: x.token,
      params: {'p_ride_id': rf2},
    );
    xOnF = r.status == 200 ? r.map['id'] as String? : null;
    if (xOnF != null) {
      await _rpc(
        'accept_booking',
        token: f.token,
        params: {'p_booking_id': xOnF},
      );
    }
  }
  r = await _rest(
    'POST',
    'conversations',
    token: x.token,
    body: {'ride_id': rf2, 'passenger_id': x.id},
  );
  final xThread = _createdId(r);
  await _rest(
    'POST',
    'user_contacts',
    token: x.token,
    body: {'user_id': x.id, 'phone': '+21698000333'},
  );
  final xPath = '${x.id}/rls-$run.png';
  r = await _storage(
    'POST',
    'object/avatars/$xPath',
    token: x.token,
    bytes: _png(),
  );
  if (r.status == 200) _storageFiles.add((x, xPath));
  _expect(
    'before the ban, X has a ride with a request, a seat, a thread and a photo',
    rx != null &&
        rg != null &&
        gOnX != null &&
        xOnF != null &&
        xThread != null &&
        r.status == 200,
  );

  r = await _rpc('test_ban_me', token: x.token);
  _expect(
    'X (a test account) is banned by the test hook',
    r.status < 300,
    r.error,
  );
  final xRecord = await record(x, x.id);
  _expect(
    'X sees the ban in their own record',
    xRecord != null && xRecord['banned_at'] != null,
  );

  void refused(String what, _Res res) =>
      _expect('banned: $what (SS008)', res.code == 'SS008', res.error);
  refused(
    'cannot publish',
    await _rest('POST', 'rides', token: x.token, body: rideBody(x, 2)),
  );
  if (rx != null) {
    refused(
      'cannot edit their ride',
      await _rest(
        'PATCH',
        'rides',
        token: x.token,
        query: {'id': 'eq.$rx'},
        body: {'description': 'edited $run'},
      ),
    );
  }
  refused(
    'cannot edit their profile',
    await _rest(
      'PATCH',
      'users',
      token: x.token,
      query: {'id': 'eq.${x.id}'},
      body: {'bio': 'banned'},
    ),
  );
  if (rg != null) {
    refused(
      'cannot request a seat',
      await _rpc('request_booking', token: x.token, params: {'p_ride_id': rg}),
    );
    refused(
      'cannot start a thread',
      await _rest(
        'POST',
        'conversations',
        token: x.token,
        body: {'ride_id': rg, 'passenger_id': x.id},
      ),
    );
  }
  if (gOnX != null) {
    refused(
      'cannot accept a passenger',
      await _rpc(
        'accept_booking',
        token: x.token,
        params: {'p_booking_id': gOnX},
      ),
    );
  }
  if (xThread != null) {
    refused(
      'cannot send a message',
      await _rest(
        'POST',
        'messages',
        token: x.token,
        body: {
          'conversation_id': xThread,
          'sender_id': x.id,
          'content': 'banned $run',
        },
      ),
    );
  }
  refused(
    'cannot change their phone',
    await _rest(
      'PATCH',
      'user_contacts',
      token: x.token,
      query: {'user_id': 'eq.${x.id}'},
      body: {'phone': '+21698000444'},
    ),
  );
  refused(
    'cannot save a plate',
    await _rest(
      'POST',
      'vehicle_plates',
      token: x.token,
      body: {'user_id': x.id, 'plate': '9 TU 9'},
    ),
  );
  refused(
    'cannot report',
    await _rest(
      'POST',
      'reports',
      token: x.token,
      body: {'reported_user_id': f.id, 'reason': 'spam'},
    ),
  );
  final xNew = '${x.id}/new-$run.png';
  r = await _storage(
    'POST',
    'object/avatars/$xNew',
    token: x.token,
    bytes: _png(),
  );
  _expect('banned: cannot upload a photo', r.status >= 400, r.error);
  if (r.status < 300) _storageFiles.add((x, xNew));
  r = await _storage(
    'POST',
    'object/avatars/$xPath',
    token: x.token,
    bytes: _png(8),
    headers: {'x-upsert': 'true'},
  );
  _expect('banned: cannot replace their photo', r.status >= 400, r.error);
  r = await _rest(
    'PATCH',
    'user_account',
    token: x.token,
    query: {'user_id': 'eq.${x.id}'},
    body: {'banned_at': null},
  );
  _expect(
    'banned: cannot lift their own ban',
    r.status == 401 || r.status == 403,
    r.error,
  );

  r = await _rest(
    'GET',
    'rides_public',
    token: x.token,
    query: {'select': 'id', 'limit': '1'},
  );
  _expect('banned: can still read', r.status == 200, r.error);
  if (xOnF != null) {
    r = await _rpc(
      'cancel_booking',
      token: x.token,
      params: {'p_booking_id': xOnF},
    );
    _expect('banned: can still cancel a booking', r.status == 200, r.error);
  }
  if (rx != null) {
    r = await _rpc(
      'cancel_ride',
      token: x.token,
      params: {'p_ride_id': rx, 'p_reason_code': 'other_transport'},
    );
    _expect('banned: can still cancel a ride', r.status == 200, r.error);
  }
  r = await _rpc('export_my_data', token: x.token);
  _expect(
    'banned: can still export their data',
    r.status == 200 && r.map['format'] == 'sureseat-export-2',
    r.error,
  );
  r = await _storage(
    'DELETE',
    'object/avatars',
    token: x.token,
    json: {
      'prefixes': [xPath],
    },
  );
  final photoGone = r.status == 200 && r.rows.length == 1;
  _expect('banned: can still delete their photo', photoGone, r.error);
  if (photoGone) _storageFiles.removeWhere((e) => e.$2 == xPath);
  // X's ride would stay without a driver after the deletion: remove it.
  if (rx != null) {
    r = await _rest('DELETE', 'rides', token: x.token, query: {'id': 'eq.$rx'});
    if (r.rows.length == 1) _createdRides.remove(rx);
  }
  final gone = await _deleteAccount(x);
  _expect('banned: can still delete their account', gone);
  if (gone) {
    _accounts.remove(x);
    _createdRides.removeWhere((_, driver) => driver == x);
  }
}

// ── 26. Migration 0009: demo mode ─────────────────────────────────────────
// R is a real test account; D is a test account that joins the demo world
// (0009's test_join_demo hook). The fence must hold both ways on every read
// path the app uses (rides and rides_public: search, ride details, My
// trips; users: profiles; ride_contacts, ride_driver_plate) and for a
// signed-out client, and refuse every write that would join the worlds.
// Then the shared visitor account (DEMO_EMAIL / DEMO_PASSWORD in the env
// file): it sees only demo data. Signing in as the visitor is the one
// thing this script does with an account it didn't create, and it only
// reads with it (its delete guard is tested by query 24, in SQL).
Future<void> _demoChecks(String run) async {
  _section('Demo (0009)');
  const terms = {'terms_version': '2026-11', 'adult_confirmed': true};
  final real = await _signUp('r', run, data: terms);
  final demo = await _signUp('d', run, data: terms);
  _expect(
    'two more test accounts signed up (R real, D demo)',
    real != null && demo != null,
  );
  if (real == null || demo == null) return;
  var r = await _rpc('test_join_demo', token: demo.token);
  if (r.status >= 300) {
    _skip(
      'demo fence: reads, writes, signed out, password, visitor account',
      'needs migration 0009 (${r.error})',
    );
    return;
  }

  final departure = _now().add(const Duration(days: 2)).toUtc();
  Future<String?> publish(_Account driver) async {
    final res = await _rest(
      'POST',
      'rides',
      token: driver.token,
      body: {
        'driver_id': driver.id,
        'departure': 'Tunis',
        'destination': 'Sousse',
        'origin_id': 'tn-tunis-tunis',
        'origin_gov': 'tn-tunis',
        'destination_id': 'tn-sousse-sousse',
        'destination_gov': 'tn-sousse',
        'departure_at': departure.toIso8601String(),
        'price_tnd': 8,
        'seats_total': 3,
        'description': 'RLS demo $run',
      },
    );
    final id = _createdId(res);
    if (id != null) _createdRides[id] = driver;
    return id;
  }

  final realRide = await publish(real);
  final demoRide = await publish(demo);
  _expect(
    'R and D each publish a Tunis → Sousse ride',
    realRide != null && demoRide != null,
  );
  if (realRide == null || demoRide == null) return;

  bool isDemoName(Object? name) => '$name'.trim().endsWith('(demo)');
  // The app's search (RideService.searchRides): rides_public, route and a
  // departure window, by departure then id.
  Future<_Res> search(String? token) => _rest(
    'GET',
    'rides_public',
    token: token,
    query: {
      'select': 'id,driver_id,driver_name',
      'origin_id': 'eq.tn-tunis-tunis',
      'destination_id': 'eq.tn-sousse-sousse',
      'departure_at': [
        'gt.${_now().toUtc().toIso8601String()}',
        'lt.${_now().add(const Duration(days: 8)).toUtc().toIso8601String()}',
      ],
      'order': 'departure_at.asc,id.asc',
      'limit': '1000',
    },
  );
  Future<_Res> everything(String? token, String table, String select) => _rest(
    'GET',
    table,
    token: token,
    query: {'select': select, 'limit': '1000'},
  );

  // Real side.
  r = await search(real.token);
  _expect(
    "real search: R's ride is there, D's and no seeded demo ride",
    r.status == 200 &&
        r.rows.any((x) => x['id'] == realRide) &&
        !r.rows.any((x) => x['id'] == demoRide || isDemoName(x['driver_name'])),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await everything(real.token, 'rides_public', 'id,driver_id,driver_name');
  _expect(
    'real session, every ride in rides_public: none is demo',
    r.status == 200 &&
        !r.rows.any(
          (x) => x['driver_id'] == demo.id || isDemoName(x['driver_name']),
        ),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await everything(real.token, 'rides', 'id,driver_id');
  _expect(
    "real session, table rides: D's ride is not there",
    r.status == 200 && !r.rows.any((x) => x['id'] == demoRide),
    r.error,
  );
  r = await everything(real.token, 'users', 'id,full_name');
  _expect(
    'real session, every profile: none is demo',
    r.status == 200 &&
        !r.rows.any((x) => x['id'] == demo.id || isDemoName(x['full_name'])),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'rides_public',
    token: real.token,
    query: {'select': 'id', 'id': 'eq.$demoRide'},
  );
  _expect(
    "real session: D's ride details by id are empty",
    r.status == 200 && r.rows.isEmpty,
    r.error,
  );
  r = await _rpc(
    'ride_contacts',
    token: real.token,
    params: {'p_ride_id': demoRide},
  );
  _expect(
    "real session: no contact for D's ride",
    r.status == 200 && r.rows.isEmpty,
    r.error,
  );
  r = await _rpc(
    'ride_driver_plate',
    token: real.token,
    params: {'p_ride_id': demoRide},
  );
  _expect(
    "real session: no plate for D's ride",
    r.status == 200 && r.body == null,
    r.error,
  );

  // Demo side.
  r = await search(demo.token);
  _expect(
    "demo search: D's ride is there, R's and no real ride",
    r.status == 200 &&
        r.rows.any((x) => x['id'] == demoRide) &&
        r.rows.every(
          (x) => x['driver_id'] == demo.id || isDemoName(x['driver_name']),
        ),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await everything(demo.token, 'rides_public', 'id,driver_id,driver_name');
  _expect(
    'demo session, every ride in rides_public: all demo',
    r.status == 200 &&
        r.rows.every(
          (x) => x['driver_id'] == demo.id || isDemoName(x['driver_name']),
        ),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await everything(demo.token, 'rides', 'id');
  _expect(
    "demo session, table rides: R's ride is not there",
    r.status == 200 && !r.rows.any((x) => x['id'] == realRide),
    r.error,
  );
  r = await everything(demo.token, 'users', 'id,full_name');
  _expect(
    'demo session, every profile: all demo',
    r.status == 200 &&
        r.rows.every((x) => x['id'] == demo.id || isDemoName(x['full_name'])),
    '${r.error}, ${r.rows.length} rows',
  );

  // Signed out (publishable key only).
  for (final (table, id) in [
    ('rides_public', demoRide),
    ('rides', demoRide),
    ('users', demo.id),
  ]) {
    r = await _rest('GET', table, query: {'select': 'id', 'id': 'eq.$id'});
    _expect(
      'signed out: no demo row in $table',
      (r.status == 200 || r.status == 401) && r.rows.isEmpty,
      'HTTP ${r.status}, ${r.rows.length} rows',
    );
  }
  r = await search(null);
  _expect(
    'signed out: the search returns no ride',
    (r.status == 200 || r.status == 401) && r.rows.isEmpty,
    'HTTP ${r.status}, ${r.rows.length} rows',
  );

  // Writes across the fence.
  r = await _rpc(
    'request_booking',
    token: demo.token,
    params: {'p_ride_id': realRide},
  );
  _expect(
    "D cannot book R's ride (as if it didn't exist, P0002)",
    r.code == 'P0002',
    r.error,
  );
  r = await _rpc(
    'request_booking',
    token: real.token,
    params: {'p_ride_id': demoRide},
  );
  _expect("R cannot book D's ride (P0002)", r.code == 'P0002', r.error);
  r = await _rest(
    'POST',
    'conversations',
    token: demo.token,
    body: {'ride_id': realRide, 'passenger_id': demo.id},
  );
  _expect("D cannot write to R about R's ride", r.status >= 400, r.error);
  r = await _rest(
    'POST',
    'conversations',
    token: real.token,
    body: {'ride_id': demoRide, 'passenger_id': real.id},
  );
  _expect("R cannot write to D about D's ride", r.status >= 400, r.error);
  for (final (who, target, ride, n) in [
    (demo, real, realRide, 'D'),
    (real, demo, demoRide, 'R'),
  ]) {
    r = await _rest(
      'POST',
      'reports',
      token: who.token,
      body: {'reported_user_id': target.id, 'reason': 'spam'},
    );
    _expect(
      '$n cannot report the other world (42501)',
      r.code == '42501',
      r.error,
    );
    r = await _rest(
      'POST',
      'reports',
      token: who.token,
      body: {'ride_id': ride, 'reason': 'spam'},
    );
    _expect(
      "$n cannot report the other world's ride (42501)",
      r.code == '42501',
      r.error,
    );
    r = await _rest(
      'POST',
      'blocks',
      token: who.token,
      body: {'blocker_id': who.id, 'blocked_id': target.id},
    );
    _expect(
      '$n cannot block the other world (42501)',
      r.code == '42501',
      r.error,
    );
  }

  // Photo upload (the two avatars policies Adam updates in the dashboard).
  final path = '${demo.id}/demo-$run.png';
  r = await _storage(
    'POST',
    'object/avatars/$path',
    token: demo.token,
    bytes: _png(),
  );
  _expect('a demo account cannot upload a photo', r.status >= 400, r.error);
  if (r.status < 300) _storageFiles.add((demo, path));

  // Password: kept for a demo account, changed for a real one.
  Future<int> changePassword(_Account who, String password) async {
    final response = await _client.put(
      _base.replace(path: '/auth/v1/user'),
      headers: {
        'apikey': _key,
        'Authorization': 'Bearer ${who.token}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'password': password}),
    );
    return response.statusCode;
  }

  final demoNew = _randomPassword();
  final demoStatus = await changePassword(demo, demoNew);
  _expect(
    'a demo account keeps its password when it asks to change it',
    await _signIn(demo.email, demo.password) != null &&
        await _signIn(demo.email, demoNew) == null,
    'change answered HTTP $demoStatus',
  );
  final realNew = _randomPassword();
  final realStatus = await changePassword(real, realNew);
  final realToken = await _signIn(real.email, realNew);
  _expect(
    'a real account still changes its password (the trigger is a no-op)',
    realStatus == 200 && realToken != null,
    'HTTP $realStatus',
  );
  if (realToken != null) {
    real.password = realNew;
    real.token = realToken;
  }

  // The shared visitor account.
  final email = _demoEmail, password = _demoPassword;
  if (email == null || password == null || password.isEmpty) {
    _skip(
      'visitor account: sees only demo data, cannot be deleted',
      'no DEMO_EMAIL / DEMO_PASSWORD in the env file',
    );
    return;
  }
  final visitor = await _signIn(email, password);
  _expect('the visitor signs in with the env credentials', visitor != null);
  if (visitor == null) return;
  r = await search(visitor);
  _expect(
    'visitor search: seeded demo rides, no real ride',
    r.status == 200 &&
        r.rows.any((x) => isDemoName(x['driver_name'])) &&
        r.rows.every(
          (x) => x['driver_id'] == demo.id || isDemoName(x['driver_name']),
        ),
    '${r.error}, ${r.rows.length} rows',
  );
  r = await _rest(
    'GET',
    'users',
    token: visitor,
    query: {'select': 'id', 'id': 'eq.${real.id}'},
  );
  _expect(
    "visitor: R's profile is hidden",
    r.status == 200 && r.rows.isEmpty,
    r.error,
  );
  final visitorId = await _userId(visitor);
  r = await _rest(
    'GET',
    'users',
    token: real.token,
    query: {'select': 'id', 'id': 'eq.$visitorId'},
  );
  _expect(
    "the visitor is in the demo world (R can't see its profile)",
    visitorId != null && r.status == 200 && r.rows.isEmpty,
    r.error,
  );
  // Never from here: "the visitor can't be deleted" is tested by
  // supabase/queries/24_test_demo_guard.sql, in SQL that always undoes
  // itself. An API call can't be made to roll back: on 2026-11-24 a
  // delete_my_account sent with "Prefer: tx=rollback, handling=strict"
  // really deleted the throwaway account it was tried on.
}

/// The signed-in account's id, from Auth, or null.
Future<String?> _userId(String token) async {
  final response = await _client.get(
    _base.replace(path: '/auth/v1/user'),
    headers: {'apikey': _key, 'Authorization': 'Bearer $token'},
  );
  if (response.statusCode != 200) return null;
  return (jsonDecode(response.body) as Map<String, dynamic>)['id'] as String?;
}

/// Signs in with email + password; the access token, or null.
Future<String?> _signIn(String email, String password) async {
  final response = await _client.post(
    _base.replace(
      path: '/auth/v1/token',
      queryParameters: {'grant_type': 'password'},
    ),
    headers: {'apikey': _key, 'Content-Type': 'application/json'},
    body: jsonEncode({'email': email, 'password': password}),
  );
  final token =
      (jsonDecode(response.body) as Map<String, dynamic>)['access_token'];
  return token is String ? token : null;
}
