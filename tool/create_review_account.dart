// Signs up the Google Play reviewer account (App access, "full access")
// through the normal public sign-up API, the way the app does: an ordinary
// account, not a demo one (it is not in private.demo_users), so reviewers
// see the real app with every feature, publishing included.
//
//   dart run tool/create_review_account.dart
//
// Email play-review@example.com; the password is made here once (24
// random characters), stored only in env/dev.json and env/prod.json
// (gitignored) as REVIEW_EMAIL / REVIEW_PASSWORD, and never printed. The
// developer copies it into Play Console. Running the tool again keeps the
// password and only checks that the account still signs in.
//
// No test clean-up touches it: queries 04/10/11/12, rls_check and the phone
// test only ever match sureseat-test-…@example.com.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

const _email = 'play-review@example.com';
const _envFiles = ['env/dev.json', 'env/prod.json'];

/// lib/core/legal.dart's Legal.termsVersion: the reviewer accepts the
/// current terms, as at sign-up in the app.
const _termsVersion = '2026-11-25';

Future<void> main() async {
  final dev = _readEnv(_envFiles.first);
  final base = Uri.parse(dev['SUPABASE_URL'] as String);
  final key = dev['SUPABASE_PUBLISHABLE_KEY'] as String;
  final headers = {'apikey': key, 'Content-Type': 'application/json'};

  var password = dev['REVIEW_PASSWORD'] as String?;
  final isNew = password == null || password.isEmpty;
  if (isNew) password = _randomPassword();
  for (final path in _envFiles) {
    if (!File(path).existsSync()) continue;
    final env = _readEnv(path);
    env['REVIEW_EMAIL'] = _email;
    env['REVIEW_PASSWORD'] = password;
    File(
      path,
    ).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(env)}\n');
    stdout.writeln(
      '$path: REVIEW_EMAIL and REVIEW_PASSWORD set '
      '(value not shown)',
    );
  }

  final client = http.Client();
  try {
    final signup = await client.post(
      base.replace(path: '/auth/v1/signup'),
      headers: headers,
      body: jsonEncode({
        'email': _email,
        'password': password,
        'data': {
          'full_name': 'Google Play Review',
          'terms_version': _termsVersion,
          'adult_confirmed': true,
        },
      }),
    );
    final body = jsonDecode(signup.body) as Map<String, dynamic>;
    final code = '${body['error_code'] ?? body['code'] ?? ''}';
    if (signup.statusCode == 200 && body['user'] != null) {
      stdout.writeln('$_email: created');
    } else if (code == 'user_already_exists' || code == 'email_exists') {
      stdout.writeln('$_email: already exists, left as it is');
      if (isNew) {
        stdout.writeln(
          'But env/*.json had no REVIEW_PASSWORD: the stored '
          'one is new and will not sign in. Stop.',
        );
        exit(1);
      }
    } else {
      stdout.writeln('$_email: FAILED (HTTP ${signup.statusCode} $code)');
      exit(1);
    }

    // The account signs in with the stored password (nothing printed).
    final signIn = await client.post(
      base.replace(
        path: '/auth/v1/token',
        queryParameters: {'grant_type': 'password'},
      ),
      headers: headers,
      body: jsonEncode({'email': _email, 'password': password}),
    );
    final ok =
        signIn.statusCode == 200 &&
        (jsonDecode(signIn.body) as Map<String, dynamic>)['access_token'] !=
            null;
    stdout.writeln(
      ok
          ? '$_email: signs in with the stored password'
          : '$_email: sign-in FAILED (HTTP ${signIn.statusCode})',
    );
    exit(ok ? 0 : 1);
  } finally {
    client.close();
  }
}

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
