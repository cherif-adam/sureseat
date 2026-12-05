import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's languages. Arabic is `ar_TN`, so dates and numbers follow
/// Tunisian conventions (Latin digits, Maghreb month names), see
/// `lib/core/formatters.dart`.
const appLocales = [Locale('fr'), Locale('en'), Locale('ar', 'TN')];

/// The language menu: each language in its own words, so the same in every
/// locale (not translated).
// l10n-ignore-start: language names are written in their own language
const languageNames = {
  'fr': '🇫🇷  Français',
  'en': '🇬🇧  English',
  'ar': '🇹🇳  العربية',
};

/// The same names without flags, for rows and labels (Profile).
const languageNativeNames = {
  'fr': 'Français',
  'en': 'English',
  'ar': 'العربية',
};
// l10n-ignore-end

/// The app locale for a language code; French for an unknown one.
Locale appLocaleFor(String languageCode) => appLocales.firstWhere(
  (l) => l.languageCode == languageCode,
  orElse: () => appLocales.first,
);

/// The first device language the app speaks, otherwise French.
Locale resolveDeviceLocale(List<Locale>? deviceLocales) {
  for (final device in deviceLocales ?? const <Locale>[]) {
    for (final supported in appLocales) {
      if (supported.languageCode == device.languageCode) return supported;
    }
  }
  return appLocales.first;
}

/// App-wide UI state: the chosen language. Sign-in state lives in
/// [AuthController] (auth_controller.dart).
///
/// Until the user picks a language, [locale] is null and the app follows
/// the device language ([resolveDeviceLocale]). A choice is kept on the
/// device in [SharedPreferences].
class AppStateProvider extends ChangeNotifier {
  /// [locale] fixes the starting language (the phone test runs in French);
  /// otherwise the saved choice, if any.
  AppStateProvider({SharedPreferences? prefs, Locale? locale})
    : _prefs = prefs {
    final saved = prefs?.getString(_key);
    if (locale != null) {
      _locale = appLocaleFor(locale.languageCode);
    } else if (saved != null) {
      _locale = appLocaleFor(saved);
    }
  }

  static const _key = 'locale';

  final SharedPreferences? _prefs;
  Locale? _locale;

  /// The chosen locale, or null to follow the device.
  Locale? get locale => _locale;

  Future<void> setLocale(Locale newLocale) async {
    final locale = appLocaleFor(newLocale.languageCode);
    if (_locale == locale) return;
    _locale = locale;
    notifyListeners();
    await _prefs?.setString(_key, locale.languageCode);
  }
}
