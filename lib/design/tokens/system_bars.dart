import 'package:flutter/services.dart';

/// Status and navigation bar styles for edge-to-edge screens (Android 15+
/// draws the app behind both bars). The status bar takes the style of the
/// region at the top of the screen: a hero header sets [onHero], the
/// canvas and app bars set [onCanvas]. The gesture bar stays transparent
/// with dark handles over the white navigation bar and sheets.
abstract final class AppSystemBars {
  /// Light status icons, over the navy hero.
  static const SystemUiOverlayStyle onHero = SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Color(0x00000000),
    systemNavigationBarDividerColor: Color(0x00000000),
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );

  /// Dark status icons, over the canvas and white app bars.
  static const SystemUiOverlayStyle onCanvas = SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Color(0x00000000),
    systemNavigationBarDividerColor: Color(0x00000000),
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  );
}
