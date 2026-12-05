/// Compile-time switches for features whose screens are ready before their
/// backend. Constant, so a feature that is off is not even in the build.
abstract final class FeatureFlags {
  /// "Try the demo" on Login. On since the demo account and its
  /// data exist (migrations 0009/0010, seed query 21); the button still
  /// hides itself in a build without DEMO_EMAIL / DEMO_PASSWORD (Demo).
  static const bool demoMode = true;
}
