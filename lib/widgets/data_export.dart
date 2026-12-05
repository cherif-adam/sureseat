import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';

/// Hands one file to the system share sheet. Tests replace it.
typedef ShareFile = Future<void> Function(XFile file, String name);

@visibleForTesting
ShareFile shareFile = _shareWithSystem;

Future<void> _shareWithSystem(XFile file, String name) async {
  await SharePlus.instance.share(
    ShareParams(files: [file], fileNameOverrides: [name]),
  );
}

/// "Download my data": everything stored about the user
/// (`export_my_data`, migration 0006) as one readable JSON file,
/// `sureseat-data-<date>.json`, through the share sheet (save it to Files,
/// send it by email...). Errors show as a snackbar.
Future<void> downloadMyData(
  BuildContext context, {
  AuthService? service,
}) async {
  final loc = AppLocalizations.of(context);
  try {
    final data = await (service ?? AuthService()).exportMyData();
    final text = const JsonEncoder.withIndent('  ').convert(data);
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final name =
        'sureseat-data-${now.year}-${two(now.month)}-${two(now.day)}.json';
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(text)),
      mimeType: 'application/json',
      name: name,
    );
    await shareFile(file, name);
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, errorMessage(loc, e));
  }
}
