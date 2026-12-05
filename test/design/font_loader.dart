import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sure_seat/design/design.dart';

/// Loads the app's bundled font and Material Icons into the test engine,
/// which otherwise draws every glyph as a box (the "Ahem" test font).
Future<void> loadAppFonts() async {
  final plex = FontLoader(AppType.fontFamily);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    plex.addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'));
  }
  await plex.load();

  // Material Icons ships with the Flutter SDK, not with the app's assets.
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/'
      'MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await loader.load();
    }
  }
}
