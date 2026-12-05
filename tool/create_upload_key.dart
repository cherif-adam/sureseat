// Creates SureSeat's Play upload key once without
// anyone seeing its password:
//
//   dart run tool/create_upload_key.dart
//
// - draws a random 32-character password (Random.secure),
// - runs keytool with it through an environment variable (never on the
//   command line, never printed),
// - writes android/key.properties (gitignored) for the release build.
//
// The keystore goes to %USERPROFILE%\upload-keystore\sureseat-upload.jks,
// outside the repo. The script stops if the keystore or key.properties
// already exists: a second key would not match the first upload.
// Back up both files, the .jks and key.properties, in two places.
import 'dart:io';
import 'dart:math';

const _alias = 'upload';

Future<void> main() async {
  final home =
      Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  if (home == null) _fail('No home folder (USERPROFILE).');
  final keyDir = Directory('$home${Platform.pathSeparator}upload-keystore');
  final keystore = File(
    '${keyDir.path}${Platform.pathSeparator}sureseat-upload.jks',
  );
  final properties = File('android${Platform.pathSeparator}key.properties');

  if (!File('pubspec.yaml').existsSync()) _fail('Run from the repo root.');
  if (keystore.existsSync()) _fail('${keystore.path} already exists.');
  if (properties.existsSync()) _fail('${properties.path} already exists.');

  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  final random = Random.secure();
  final password = List.generate(
    32,
    (_) => chars[random.nextInt(chars.length)],
  ).join();

  keyDir.createSync(recursive: true);
  final result = await Process.run(
    'keytool',
    [
      '-genkeypair',
      '-keystore',
      keystore.path,
      '-storetype',
      'PKCS12',
      '-alias',
      _alias,
      '-keyalg',
      'RSA',
      '-keysize',
      '4096',
      '-validity',
      '10000',
      '-dname',
      'CN=SureSeat, O=SureSeat, C=TN',
      '-storepass:env',
      'SURESEAT_UPLOAD_PASSWORD',
      '-keypass:env',
      'SURESEAT_UPLOAD_PASSWORD',
      '-noprompt',
    ],
    environment: {'SURESEAT_UPLOAD_PASSWORD': password},
    runInShell: false,
  );
  if (result.exitCode != 0 || !keystore.existsSync()) {
    // keytool's own message, which never contains the password.
    _fail('keytool failed (${result.exitCode}): ${result.stderr}');
  }

  final storeFile = keystore.path.replaceAll(r'\', '/');
  properties.writeAsStringSync(
    '# Play upload key. Secret: never commit, never share.\n'
    '# Back up this file and $storeFile in two places.\n'
    'storeFile=$storeFile\n'
    'keyAlias=$_alias\n'
    'storePassword=$password\n'
    'keyPassword=$password\n',
  );
  stdout.writeln('Upload key created: ${keystore.path}');
  stdout.writeln('Release signing config written: ${properties.path}');
  stdout.writeln('The password is only in key.properties: nothing printed.');
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
