import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/core/labels.dart';
import 'package:sure_seat/l10n/app_localizations.dart';
import 'package:sure_seat/models/ride.dart';

/// Labels that depend on migration 0006: reason codes and rides whose
/// driver deleted their account.
void main() {
  Ride ride({String? driverId, String? driverName}) => Ride.fromJson({
    'id': 'r1',
    'driver_id': driverId,
    'driver_name': driverName,
    'departure': 'Tunis',
    'destination': 'Sousse',
    'time': '08:00',
    'price': '10 DT',
    'available_seats': 2,
  });

  for (final (lang, deleted, breakdown) in [
    ('fr', 'Compte supprimé', 'Voiture en panne'),
    ('en', 'Deleted account', 'Car broke down'),
    ('ar', 'حساب محذوف', 'عطل في السيارة'),
  ]) {
    final loc = lookupAppLocalizations(Locale(lang));

    test('$lang: a ride without a driver reads "$deleted"', () {
      final gone = ride();
      expect(gone.driverDeleted, isTrue);
      expect(driverLabel(loc, gone), deleted);
      expect(
        driverLabel(loc, ride(driverId: 'd1', driverName: 'Sami Ben Ali')),
        'Sami Ben Ali',
      );
    });

    test('$lang: reason codes are translated, old text shown as written', () {
      expect(cancelReasonText(loc, 'car_breakdown', null), breakdown);
      expect(
        cancelReasonText(loc, 'car_breakdown', ' Pneu '),
        '$breakdown — Pneu',
      );
      expect(
        cancelReasonText(loc, null, 'Voiture en panne'),
        'Voiture en panne',
      );
      expect(cancelReasonText(loc, null, '  '), isNull);
      expect(cancelReasonText(loc, 'some_future_code', null), loc.reasonOther);
    });
  }
}
