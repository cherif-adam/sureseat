/// Dates, times, numbers and prices in the user's language (I-6).
///
/// Arabic uses Tunisian conventions, `ar_TN`: Latin digits, a comma for
/// decimals and the Maghreb month names (جانفي، فيفري...). intl has no
/// ar_TN data, so [initFormats] registers it from ar_DZ, which follows the
/// same conventions.
library;

import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_custom.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/date_symbols.dart';
import 'package:intl/date_time_patterns.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:intl/number_symbols_data.dart';

import '../l10n/app_localizations.dart';

/// Loads the date and number data for every app locale. Call it once
/// before runApp (and in tests that format dates).
Future<void> initFormats() async {
  await initializeDateFormatting();
  if (!DateFormat.localeExists('ar_TN')) {
    final dz = dateTimeSymbolMap()['ar_DZ'] as DateSymbols;
    initializeDateFormattingCustom(
      locale: 'ar_TN',
      symbols: DateSymbols.deserializeFromMap(
        dz.serializeToMap()..['NAME'] = 'ar_TN',
      ),
      patterns: dateTimePatternMap()['ar_DZ'],
    );
  }
  numberFormatSymbols.putIfAbsent('ar_TN', () => numberFormatSymbols['ar_DZ']!);
}

/// Formats for one locale: `Formats.of(context)` in widgets.
class Formats {
  Formats(this.localeName, this._loc);

  factory Formats.of(BuildContext context) => Formats(
    Localizations.localeOf(context).toString(),
    AppLocalizations.of(context),
  );

  /// The intl locale: 'fr', 'en' or 'ar_TN'.
  final String localeName;
  final AppLocalizations _loc;

  bool get _rtl => Bidi.isRtlLanguage(localeName);

  // intl parses a pattern each time a DateFormat or NumberFormat is made;
  // lists format every row, so each pattern is made once per locale.
  static final _dates = <String, DateFormat>{};
  static final _numbers = <String, NumberFormat>{};

  DateFormat _date(String skeleton, DateFormat Function(String) make) =>
      _dates.putIfAbsent('$localeName|$skeleton', () => make(localeName));

  /// "Aujourd'hui", "Demain" or "17 nov." for a ride's day.
  String rideDate(DateTime date, {DateTime? now}) {
    final days = _daysFrom(now ?? DateTime.now(), date);
    if (days == 0) return _loc.today;
    if (days == 1) return _loc.tomorrow;
    return _date(DateFormat.ABBR_MONTH_DAY, DateFormat.MMMd).format(date);
  }

  /// A message's time in a list: "14:05" today, "Hier", otherwise "17 nov.".
  String messageTime(DateTime time, {DateTime? now}) {
    final days = _daysFrom(now ?? DateTime.now(), time);
    if (days == 0) {
      return _date(DateFormat.HOUR24_MINUTE, DateFormat.Hm).format(time);
    }
    if (days == -1) return _loc.yesterday;
    return _date(DateFormat.ABBR_MONTH_DAY, DateFormat.MMMd).format(time);
  }

  /// The day picked for a new ride: "Aujourd'hui", "Demain" or
  /// "lun. 17 nov.".
  String pickedDay(DateTime date, {DateTime? now}) {
    final days = _daysFrom(now ?? DateTime.now(), date);
    if (days == 0) return _loc.today;
    if (days == 1) return _loc.tomorrow;
    return _date(
      DateFormat.ABBR_MONTH_WEEKDAY_DAY,
      DateFormat.MMMEd,
    ).format(date);
  }

  /// A departure time, "07:30" (24 h, Latin digits in every language).
  String time(DateTime time) =>
      _date(DateFormat.HOUR24_MINUTE, DateFormat.Hm).format(time);

  /// A month and year, "novembre 2026" (Profile: member since).
  String monthYear(DateTime date) =>
      _date(DateFormat.YEAR_MONTH, DateFormat.yMMMM).format(date);

  /// "10 DT", "10 TND" or "10 د.ت"; decimals in the locale's style.
  String price(num amount) {
    final whole = amount == amount.roundToDouble();
    final number = _numbers
        .putIfAbsent(
          '$localeName|$whole',
          () => NumberFormat.decimalPatternDigits(
            locale: localeName,
            decimalDigits: whole ? 0 : null,
          ),
        )
        .format(amount);
    return _loc.priceAmount(ltr(number));
  }

  /// A stored price (rides.price is text such as "10 DT") in the user's
  /// language; the stored text as is when it holds no number.
  String storedPrice(String? stored) {
    final amount = parsePrice(stored);
    return amount == null ? (stored ?? '') : price(amount);
  }

  /// Keeps [text] left-to-right inside right-to-left text (phone numbers,
  /// prices), with Unicode isolates. Unchanged in French and English.
  String ltr(String text) => _rtl ? '\u2066$text\u2069' : text;

  /// The direction of a user's own words (a message), whatever the app's
  /// language: French in the Arabic app reads left to right, with its
  /// punctuation where it belongs, and Arabic in the French app right to
  /// left.
  static TextDirection directionOf(String text) =>
      Bidi.detectRtlDirectionality(text)
      ? TextDirection.rtl
      : TextDirection.ltr;

  /// Calendar days from [now] to [day] (rounded, so a daylight-saving
  /// change can't turn tomorrow into today).
  static int _daysFrom(DateTime now, DateTime day) =>
      (DateTime(
                day.year,
                day.month,
                day.day,
              ).difference(DateTime(now.year, now.month, now.day)).inHours /
              24)
          .round();
}

/// The amount in a stored price: "10 DT" → 10, "7,5" → 7.5; null if none.
num? parsePrice(String? stored) {
  final match = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(stored ?? '');
  if (match == null) return null;
  return num.tryParse(match.group(0)!.replaceAll(',', '.'));
}
