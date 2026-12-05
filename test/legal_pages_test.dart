// The app opens the published legal pages (their sources live in
// the separate sureseat-legal repository) in the user's language, and the
// terms version it records fits the database rule.
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/core/legal.dart';

void main() {
  test('the pages open in the app language, French otherwise', () {
    expect(
      Legal.pageUrl(LegalPage.privacy, 'ar').toString(),
      '${Legal.pagesBase}/ar/privacy.html',
    );
    expect(
      Legal.pageUrl(LegalPage.terms, 'en').toString(),
      '${Legal.pagesBase}/en/terms.html',
    );
    expect(
      Legal.pageUrl(LegalPage.deleteAccount, 'de').toString(),
      '${Legal.pagesBase}/fr/delete-account.html',
    );
  });

  test('the terms version fits the database rule (migration 0007)', () {
    expect(
      RegExp(r'^[0-9A-Za-z._-]{1,20}$').hasMatch(Legal.termsVersion),
      isTrue,
    );
  });
}
