// Signs up the eight demo accounts through the normal public sign-up
// API, the way the app does: demo-<key>@example.com for the keys
// visitor, d1–d4, p1–p3. Supabase query 21 (run by Adam) then registers
// them in the demo world and builds their data.
//
//   dart run tool/create_demo_accounts.dart
//
// The visitor is the shared account behind "Try the demo": its email and
// password go into env/dev.json and env/prod.json (gitignored) as
// DEMO_EMAIL and DEMO_PASSWORD, made here once if missing and never printed.
// The seven characters get random passwords that nobody keeps: nobody signs
// in as them. An account that already exists is left as it is.
//
// The demo password ships inside the app (that is the point of a public
// demo); migration 0009 makes sure it can only reach demo data and can't be
// changed or deleted.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

const _keys = ['visitor', 'd1', 'd2', 'd3', 'd4', 'p1', 'p2', 'p3'];
const _envFiles = ['env/dev.json', 'env/prod.json'];

Future<void> main() async {
  final dev = _readEnv(_envFiles.first);
  final base = Uri.parse(dev['SUPABASE_URL'] as String);
  final key = dev['SUPABASE_PUBLISHABLE_KEY'] as String;

  // The visitor's credentials: the same in both env files.
  var password = dev['DEMO_PASSWORD'] as String?;
  if (password == null || password.isEmpty) {
    password = _randomPassword();
  }
  for (final path in _envFiles) {
    if (!File(path).existsSync()) continue;
    final env = _readEnv(path);
    env['DEMO_EMAIL'] = _email('visitor');
    env['DEMO_PASSWORD'] = password;
    File(
      path,
    ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(env)}\n');
    stdout.writeln('$path: DEMO_EMAIL and DEMO_PASSWORD set (value not shown)');
  }

  final client = http.Client();
  var failed = 0;
  for (final k in _keys) {
    final response = await client.post(
      base.replace(path: '/auth/v1/signup'),
      headers: {'apikey': key, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': _email(k),
        'password': k == 'visitor' ? password : _randomPassword(),
        'data': {
          'full_name': 'Demo $k',
          'terms_version': 'demo',
          'adult_confirmed': true,
        },
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final code = '${body['error_code'] ?? body['code'] ?? ''}';
    if (response.statusCode == 200 && body['user'] != null) {
      stdout.writeln('${_email(k)}: created');
    } else if (code == 'user_already_exists' || code == 'email_exists') {
      stdout.writeln('${_email(k)}: already exists, left as it is');
    } else {
      failed++;
      stdout.writeln(
        '${_email(k)}: FAILED (HTTP ${response.statusCode} $code)',
      );
    }
  }
  client.close();
  stdout.writeln(
    failed == 0
        ? 'Done. Next: Adam runs supabase/queries/21_demo_seed.sql.'
        : '$failed account(s) failed.',
  );
  exit(failed == 0 ? 0 : 1);
}

String _email(String key) => 'demo-$key@example.com';

Map<String, dynamic> _readEnv(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// 24 characters, at least one letter and one digit (the sign-up rule).
String _randomPassword() {
  const chars = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = Random.secure();
  while (true) {
    final p = List.generate(24, (_) => chars[rnd.nextInt(chars.length)]).join();
    if (RegExp('[A-Za-z]').hasMatch(p) && RegExp('[0-9]').hasMatch(p)) {
      return p;
    }
  }
}
