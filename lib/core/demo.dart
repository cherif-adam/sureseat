import 'feature_flags.dart';

/// Demo mode (migrations 0009/0010). "Try the demo" on Login signs in
/// to one shared account whose email and password come from the build
/// (`--dart-define-from-file=env/<flavour>.json`: DEMO_EMAIL, DEMO_PASSWORD).
/// They are not secret: the database fences that account into a demo world
/// (it sees and reaches only demo data, can't change its password or be
/// deleted) and rebuilds that world every night.
///
/// In a demo session the app shows the demo banner on every screen and hides
/// what the visitor shouldn't touch: the phone field, the photo picker and
/// Delete account. (The app has no change-password or change-email screen.)
abstract final class Demo {
  /// From the build; tests set them.
  static String email = const String.fromEnvironment('DEMO_EMAIL');
  static String password = const String.fromEnvironment('DEMO_PASSWORD');

  /// "Try the demo" is shown only when the build carries the account.
  static bool get available =>
      FeatureFlags.demoMode && email.isNotEmpty && password.isNotEmpty;

  /// True for the demo account's email (any case).
  static bool isDemoEmail(String? value) =>
      email.isNotEmpty &&
      value != null &&
      value.toLowerCase() == email.toLowerCase();
}
