/// The published legal pages (repository sureseat-legal).
enum LegalPage {
  privacy('privacy.html'),
  terms('terms.html'),
  deleteAccount('delete-account.html');

  const LegalPage(this.file);
  final String file;
}

/// What sign-up records about the terms, the published pages, and
/// the password rule.
abstract final class Legal {
  /// The version of the terms of use and privacy policy a new account
  /// accepts, sent in the sign-up metadata and stored on the profile
  /// (migration 0007): the version date printed on the published pages.
  /// Change both together.
  static const termsVersion = '2026-11-25';

  /// Where the legal pages are published (GitHub Pages of the public repo
  /// sureseat-legal).
  static const pagesBase = 'https://cherif-adam.github.io/sureseat-legal';

  /// The contact address printed on the legal pages and the store listing:
  /// Settings → Contact support writes to it.
  static const supportEmail = 'ademcherif209@gmail.com';

  /// Who made the app, shown in Settings → About and on the store listing
  /// ("Développé par …"). A name, in Latin letters in every language.
  static const developerName = 'Adam Cherif'; // l10n-ignore: a person's name

  /// [page] in the app's language (French for any other).
  static Uri pageUrl(LegalPage page, String languageCode) {
    final lang = const {'fr', 'en', 'ar'}.contains(languageCode)
        ? languageCode
        : 'fr';
    return Uri.parse('$pagesBase/$lang/${page.file}');
  }

  /// Minimum password length, as set in Supabase Auth.
  static const passwordMinLength = 8;
}

/// True for a password the app accepts at sign-up: at least
/// [Legal.passwordMinLength] characters with at least one letter and one
/// digit (Latin letters and 0-9: the rule Supabase Auth's "letters and
/// digits" setting checks).
bool isStrongPassword(String password) =>
    password.length >= Legal.passwordMinLength &&
    RegExp('[A-Za-z]').hasMatch(password) &&
    RegExp('[0-9]').hasMatch(password);
