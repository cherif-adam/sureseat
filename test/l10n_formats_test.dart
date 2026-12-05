// Dates, numbers and prices per locale (ar_TN with Latin digits),
// ICU plurals, the chosen language kept on the device, and the three ARB
// files in step.
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_seat/core/formatters.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/providers/app_state_provider.dart';

void main() {
  setUpAll(initFormats);

  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar', 'TN'));
  final arabicIndicDigit = RegExp('[\u0660-\u0669\u06F0-\u06F9]');
  final now = DateTime(2026, 11, 17, 9);

  group('dates', () {
    test('ar_TN: Maghreb month names, Latin digits', () {
      final text = DateFormat.MMMd('ar_TN').format(DateTime(2027, 1, 5));
      expect(text, contains('جانفي'));
      expect(text, contains('5'));
      expect(text, isNot(contains(arabicIndicDigit)));
      expect(
        DateFormat.Hm('ar_TN').format(DateTime(2026, 1, 1, 14, 5)),
        '14:05',
      );
    });

    test('ride days: today, tomorrow, then the date', () {
      final f = Formats('fr', fr);
      expect(f.rideDate(now, now: now), "Aujourd'hui");
      expect(f.rideDate(now.add(const Duration(days: 1)), now: now), 'Demain');
      expect(f.rideDate(DateTime(2026, 11, 20), now: now), '20 nov.');
      final a = Formats('ar_TN', ar);
      expect(a.rideDate(now, now: now), 'اليوم');
      expect(a.rideDate(DateTime(2026, 11, 20), now: now), contains('نوفمبر'));
      expect(
        Formats('en', en).rideDate(DateTime(2026, 11, 20), now: now),
        'Nov 20',
      );
    });

    test('message times: the hour today, yesterday, then the date', () {
      final a = Formats('ar_TN', ar);
      expect(a.messageTime(DateTime(2026, 11, 17, 14, 5), now: now), '14:05');
      expect(a.messageTime(DateTime(2026, 11, 16, 8), now: now), 'أمس');
      expect(
        Formats('fr', fr).messageTime(DateTime(2026, 11, 16), now: now),
        'Hier',
      );
    });

    test('the picked day names the weekday', () {
      expect(
        Formats('fr', fr).pickedDay(DateTime(2026, 11, 23), now: now),
        'lun. 23 nov.',
      );
    });
  });

  group('prices', () {
    test('DT in French, TND in English, د.ت in Arabic', () {
      expect(Formats('fr', fr).price(10), '10 DT');
      expect(Formats('en', en).price(10), '10 TND');
      // The amount is isolated left to right inside Arabic text.
      expect(Formats('ar_TN', ar).price(10), '\u206610\u2069 د.ت');
    });

    test('decimals follow the locale', () {
      expect(Formats('fr', fr).price(7.5), '7,5 DT');
      expect(Formats('en', en).price(7.5), '7.5 TND');
      expect(Formats('ar_TN', ar).price(7.5), '\u20667,5\u2069 د.ت');
    });

    test('stored prices ("10 DT") are read back', () {
      expect(parsePrice('10 DT'), 10);
      expect(parsePrice('7,5 DT'), 7.5);
      expect(parsePrice('12'), 12);
      expect(parsePrice('gratuit'), isNull);
      expect(Formats('en', en).storedPrice('10 DT'), '10 TND');
      expect(Formats('en', en).storedPrice('gratuit'), 'gratuit');
    });

    test('ltr() only isolates in right-to-left locales', () {
      expect(Formats('fr', fr).ltr('+216 22 123 456'), '+216 22 123 456');
      expect(Formats('ar_TN', ar).ltr('+216'), '\u2066+216\u2069');
    });
  });

  group('plurals', () {
    test('Arabic seats use all six forms', () {
      expect(ar.seatsLeft(0), 'مكتملة');
      expect(ar.seatsLeft(1), 'مقعد واحد');
      expect(ar.seatsLeft(2), 'مقعدان');
      expect(ar.seatsLeft(3), '3 مقاعد');
      expect(ar.seatsLeft(11), '11 مقعدًا');
      expect(ar.seatsLeft(100), '100 مقعد');
    });

    test('French and English', () {
      expect(fr.seatsAvailable(1), '1 place disponible');
      expect(fr.seatsAvailable(4), '4 places disponibles');
      expect(fr.seatsLeft(0), 'Complet');
      expect(fr.ridesCount(1), '1 trajet');
      expect(fr.ridesCount(2), '2 trajets');
      expect(fr.results(0), 'Aucun résultat');
      expect(en.results(1), '1 result');
      expect(en.results(5), '5 results');
      expect(ar.ridesCount(2), 'رحلتان');
      expect(ar.results(7), '7 نتائج');
    });
  });

  group('language', () {
    test('follows the device, French when the device language is unknown', () {
      expect(resolveDeviceLocale(null), const Locale('fr'));
      expect(resolveDeviceLocale(const [Locale('de')]), const Locale('fr'));
      expect(
        resolveDeviceLocale(const [Locale('en', 'US')]),
        const Locale('en'),
      );
      expect(
        resolveDeviceLocale(const [Locale('de'), Locale('ar', 'EG')]),
        const Locale('ar', 'TN'),
      );
    });

    test('a chosen language is kept on the device', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final state = AppStateProvider(prefs: prefs);
      var notified = 0;
      state.addListener(() => notified++);
      expect(state.locale, isNull); // follows the device

      await state.setLocale(const Locale('ar'));
      expect(state.locale, const Locale('ar', 'TN'));
      expect(notified, 1);
      await state.setLocale(const Locale('ar')); // same: no notification
      expect(notified, 1);

      expect(prefs.getString('locale'), 'ar');
      expect(AppStateProvider(prefs: prefs).locale, const Locale('ar', 'TN'));
    });
  });

  // A counted noun in Arabic takes ICU plural forms (one,
  // two, few, many, other), never one fixed word.
  test('Arabic counts: full rides, free seats, pending requests, results', () {
    expect(ar.detailsFull(1), 'مكتملة (مقعد واحد)');
    expect(ar.detailsFull(2), 'مكتملة (مقعدان)');
    expect(ar.detailsFull(4), 'مكتملة (4 مقاعد)');
    expect(ar.detailsFull(11), 'مكتملة (11 مقعدًا)');
    expect(ar.detailsSeats(1, 4), 'مقعد واحد شاغر من 4');
    expect(ar.detailsSeats(2, 4), 'مقعدان شاغران من 4');
    expect(ar.detailsSeats(3, 4), '3 مقاعد شاغرة من 4');
    expect(ar.pendingCount(1), 'طلب واحد في الانتظار');
    expect(ar.pendingCount(2), 'طلبان في الانتظار');
    expect(ar.pendingCount(5), '5 طلبات في الانتظار');
    expect(ar.resultsMore(20), '+20 نتيجة');
    expect(ar.resultsMore(5), '+5 نتائج');
    expect(fr.detailsFull(1), 'Complet (1 place)');
    expect(fr.detailsFull(3), 'Complet (3 places)');
    expect(en.detailsSeats(1, 3), '1 seat free of 3');
  });

  test('the three ARB files have the same keys and placeholders', () {
    Map<String, dynamic> read(String lang) =>
        jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
            as Map<String, dynamic>;
    final template = read('fr');
    final keys = template.keys.where((k) => !k.startsWith('@')).toSet();
    for (final lang in ['en', 'ar']) {
      final other = read(lang);
      expect(
        other.keys.where((k) => !k.startsWith('@')).toSet(),
        keys,
        reason: 'app_$lang.arb',
      );
      for (final key in keys) {
        final meta = template['@$key'] as Map<String, dynamic>?;
        final placeholders =
            (meta?['placeholders'] as Map<String, dynamic>?)?.keys ?? const [];
        for (final p in placeholders) {
          expect(
            other[key] as String,
            matches(RegExp('\\{$p[},]')),
            reason: '$lang: $key lost {$p}',
          );
        }
      }
    }
  });
}
