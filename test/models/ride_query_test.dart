// RideQuery (Search's server query) and RideDraft (Publish), as pure logic.
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/models/ride_draft.dart';
import 'package:sure_seat/models/ride_query.dart';

void main() {
  group('RideQuery', () {
    test('an empty query is not narrowed and has no time window', () {
      const query = RideQuery();
      expect(query.isNarrowed, isFalse);
      expect(query.filterCount, 0);
      expect(query.window(), (null, null));
    });

    test('filterCount counts the sheet filters, not the route', () {
      final day = DateTime(2026, 3, 1);
      // A part of the day means nothing without a day.
      expect(const RideQuery(dayPart: DayPart.morning).filterCount, 0);
      expect(RideQuery(day: day, dayPart: DayPart.morning).filterCount, 1);
      expect(const RideQuery(acOnly: true, bigLuggage: true).filterCount, 2);
      const route = RideQuery(fromId: 'tn-tunis-tunis');
      expect(route.filterCount, 0);
      expect(route.isNarrowed, isTrue);
    });

    test('the time window follows the day and its part, in UTC', () {
      final day = DateTime(2026, 3, 1);

      final (allStart, allEnd) = RideQuery(day: day).window();
      expect(allStart, DateTime(2026, 3, 1).toUtc());
      expect(allEnd, DateTime(2026, 3, 2).toUtc());

      final (pmStart, pmEnd) = RideQuery(
        day: day,
        dayPart: DayPart.afternoon,
      ).window();
      expect(pmStart, DateTime(2026, 3, 1, 12).toUtc());
      expect(pmEnd, DateTime(2026, 3, 1, 18).toUtc());

      // The evening runs to midnight, i.e. the start of the next day.
      final (_, eveningEnd) = RideQuery(
        day: day,
        dayPart: DayPart.evening,
      ).window();
      expect(eveningEnd, DateTime(2026, 3, 2).toUtc());
      expect(eveningEnd!.isUtc, isTrue);
    });

    test('copyWith can clear a field and keeps the ones not given', () {
      final query = RideQuery(
        fromId: 'tn-tunis',
        fromIsGovernorate: true,
        toId: 'tn-sousse-sousse',
        day: DateTime(2026, 3, 1),
        dayPart: DayPart.morning,
        acOnly: true,
      );

      final cleared = query.copyWith(day: () => null, dayPart: () => null);
      expect(cleared.day, isNull);
      expect(cleared.dayPart, isNull);
      expect(cleared.fromId, 'tn-tunis');
      expect(cleared.fromIsGovernorate, isTrue);
      expect(cleared.toId, 'tn-sousse-sousse');
      expect(cleared.acOnly, isTrue);

      final swapped = query.copyWith(fromId: () => 'tn-sfax-sfax');
      expect(swapped.fromId, 'tn-sfax-sfax');
      expect(swapped.day, DateTime(2026, 3, 1));
    });
  });

  test('RideDraft: no departure until day, hour and minute are all set', () {
    final draft = RideDraft()..day = DateTime(2026, 3, 1);
    expect(draft.departure, isNull);
    expect(draft.isFuture(DateTime(2026, 2, 1)), isFalse);
    expect(draft.hasRoute, isFalse);

    draft
      ..hour = 7
      ..minute = 45
      ..fromId = 'tn-tunis-tunis';
    expect(draft.departure, DateTime(2026, 3, 1, 7, 45));
    expect(draft.isFuture(DateTime(2026, 2, 1)), isTrue);
    // One town is not a route yet.
    expect(draft.hasRoute, isFalse);
    expect(draft.sameTown, isFalse);
  });
}
