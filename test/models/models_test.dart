// Parsing and derived getters of the data models, without any backend:
// the rows below have the shapes Supabase returns (rides_public, bookings
// with a users join, users, messages, conversations with their embeds).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/models/app_user.dart';
import 'package:sure_seat/models/booking.dart';
import 'package:sure_seat/models/conversation.dart';
import 'package:sure_seat/models/message.dart';
import 'package:sure_seat/models/ride.dart';

Map<String, dynamic> _rideRow([Map<String, dynamic> extra = const {}]) => {
  'id': 'r1',
  'departure': 'Tunis',
  'destination': 'Sousse',
  'time': '08:30:00',
  'ride_date': '2026-03-01',
  'price': '10 DT',
  'available_seats': 2,
  ...extra,
};

void main() {
  group('Ride.fromJson', () {
    test('a full rides_public row uses the 0005 columns', () {
      final ride = Ride.fromJson(
        _rideRow({
          'driver_id': 'd1',
          'driver_name': 'Sami',
          'driver_initials': 'S',
          'departure_at': '2026-03-01T07:30:00Z',
          'status': 'cancelled',
          'seats_total': 4,
          'price_tnd': 9.5,
          'origin_id': 'tn-tunis-tunis',
          'destination_gov': 'tn-sousse',
          'has_ac': true,
          'luggage': 'large',
          'cancel_reason_code': 'car_breakdown',
        }),
      );

      expect(ride.departureAt, DateTime.utc(2026, 3, 1, 7, 30));
      expect(ride.localDeparture, DateTime.utc(2026, 3, 1, 7, 30).toLocal());
      // The numeric column wins over the old text price.
      expect(ride.seatPrice, 9.5);
      expect(ride.isCancelled, isTrue);
      expect(ride.isCompleted, isFalse);
      expect(ride.seatsTotal, 4);
      expect(ride.originId, 'tn-tunis-tunis');
      expect(ride.destinationGov, 'tn-sousse');
      expect(ride.hasPreferences, isTrue);
      expect(ride.cancelReasonCode, 'car_breakdown');
      expect(ride.driverDeleted, isFalse);
    });

    test('a legacy row falls back on the text columns and safe defaults', () {
      final ride = Ride.fromJson(_rideRow({'price': '12,5 TND'}));

      // No driver id: the driver deleted their account (migration 0006).
      expect(ride.driverDeleted, isTrue);
      expect(ride.driverInitials, '??');
      expect(ride.driverRating, 5.0);
      expect(ride.avatarColor, const Color(0xFF1565C0));
      expect(ride.status, 'scheduled');
      expect(ride.departureAt, isNull);
      // Departure rebuilt from ride_date + time, on the phone's clock.
      expect(ride.localDeparture, DateTime(2026, 3, 1, 8, 30));
      // "12,5 TND" read with a decimal comma.
      expect(ride.seatPrice, 12.5);
      expect(ride.hasPreferences, isFalse);
    });

    test('full, completed and done', () {
      final now = DateTime.now().toUtc();
      Ride at(Duration ago, {int? minutes, String status = 'scheduled'}) =>
          Ride.fromJson(
            _rideRow({
              'driver_id': 'd1',
              'departure_at': now.subtract(ago).toIso8601String(),
              'status': status,
              'est_duration_min': ?minutes,
            }),
          );

      expect(Ride.fromJson(_rideRow({'available_seats': 0})).isFull, isTrue);
      expect(Ride.fromJson(_rideRow()).isFull, isFalse);
      expect(at(const Duration(hours: -2), status: 'completed').isDone, isTrue);
      // Unknown duration: 6 hours, as the server's lifecycle job assumes.
      expect(at(const Duration(hours: 1)).isDone, isFalse);
      expect(at(const Duration(hours: 7)).isDone, isTrue);
      // A known 30-minute trip that left an hour ago has arrived.
      expect(at(const Duration(hours: 1), minutes: 30).isDone, isTrue);
      // A cancelled ride is never "done", whatever the time.
      expect(at(const Duration(hours: 7), status: 'cancelled').isDone, isFalse);
    });
  });

  group('Booking', () {
    test('fromJson reads the joined passenger and the seat check', () {
      final booking = Booking.fromJson({
        'id': 'b1',
        'ride_id': 'r1',
        'passenger_id': 'p1',
        'status': 'pending',
        'created_at': '2026-03-01T07:00:00Z',
        'seats': 2,
        'ride_seats_free': 1,
        'users': {'full_name': 'Leila'},
      });

      expect(booking.passengerName, 'Leila');
      expect(booking.seats, 2);
      expect(booking.createdAt, DateTime.utc(2026, 3, 1, 7));
      // Two seats asked, one left: the driver cannot accept.
      expect(booking.rideHasNoRoom, isTrue);
    });

    test('defaults for an old booking, and what the app writes', () {
      final booking = Booking.fromJson({
        'id': 'b2',
        'ride_id': 'r1',
        'passenger_id': 'p1',
        'status': 'cancelled',
        'cancelled_by': 'driver',
        'cancel_reason_code': 'schedule_change',
      });

      expect(booking.seats, 1);
      expect(booking.passengerName, isNull);
      expect(booking.rideHasNoRoom, isFalse);
      expect(booking.cancelledBy, 'driver');
      expect(booking.cancelReasonCode, 'schedule_change');
      // Only these three columns are sent; the database sets the rest.
      expect(booking.toJson(), {
        'ride_id': 'r1',
        'passenger_id': 'p1',
        'status': 'cancelled',
      });
    });
  });

  test(
    'AppUser.fromJson keeps optional profile fields and drops a bad date',
    () {
      final user = AppUser.fromJson({
        'id': 'u1',
        'full_name': 'Nour',
        'created_at': 'not a date',
        'bio': 'Commute Kairouan-Sousse',
        'vehicle_model': 'Clio',
      });

      expect(user.createdAt, isNull);
      expect(user.bio, 'Commute Kairouan-Sousse');
      expect(user.vehicleModel, 'Clio');
      expect(user.vehicleColour, isNull);
      expect(user.toJson().containsKey('created_at'), isFalse);
      expect(user.toJson()['full_name'], 'Nour');
    },
  );

  test('Message.fromJson reads UTC into local time; toJson sends no id', () {
    final message = Message.fromJson({
      'id': 'm1',
      'conversation_id': 'c1',
      'sender_id': 'u1',
      'content': 'Salut',
      'created_at': '2026-03-01T07:00:00Z',
    });

    expect(message.createdAt, DateTime.utc(2026, 3, 1, 7).toLocal());
    expect(message.createdAt.isUtc, isFalse);
    expect(message.toJson(), {
      'conversation_id': 'c1',
      'sender_id': 'u1',
      'content': 'Salut',
    });
  });

  group('Conversation', () {
    final ride = <String, dynamic>{
      'id': 'r1',
      'departure': 'Tunis',
      'destination': 'Sousse',
      'ride_date': '2026-03-01',
      'time': '08:30',
      'driver_id': 'd1',
      'driver_name': 'Old name',
      'driver': {'full_name': 'Sami', 'avatar_url': 'https://x/sami.png'},
    };

    test('fromJson: profiles, last message, and the other person', () {
      final c = Conversation.fromJson({
        'id': 'c1',
        'passenger_id': 'p1',
        'created_at': '2026-02-28T10:00:00Z',
        'ride': ride,
        'passenger': {'full_name': 'Leila', 'avatar_url': null},
        'messages': [
          {
            'content': 'On se voit à la gare',
            'created_at': '2026-03-01T06:00:00Z',
            'sender_id': 'd1',
          },
        ],
      }, bookingStatus: 'accepted');

      // The driver's current profile name wins over the copy on the ride.
      expect(c.driverName, 'Sami');
      expect(c.lastMessage, 'On se voit à la gare');
      expect(c.sortTime, DateTime.utc(2026, 3, 1, 6).toLocal());
      expect(c.bookingStatus, 'accepted');
      expect(c.isDriver('d1'), isTrue);
      expect(c.isDriver(null), isFalse);
      expect(c.otherName('d1'), 'Leila');
      expect(c.otherName('p1'), 'Sami');
      expect(c.otherAvatarUrl('p1'), 'https://x/sami.png');
      expect(c.otherAvatarUrl('d1'), isNull);
    });

    test('a thread nobody wrote in yet gets its id from the first message', () {
      final c = Conversation.notStarted(
        ride: {...ride}..remove('driver'),
        passengerId: 'p1',
        passengerName: 'Leila',
      );

      expect(c.id, isNull);
      expect(c.lastMessage, isNull);
      // Without the driver embed, the name stored on the ride is used.
      expect(c.driverName, 'Old name');
      expect(c.sortTime, c.createdAt);

      final saved = c.withId('c9');
      expect(saved.id, 'c9');
      expect(saved.rideId, 'r1');
      expect(saved.passengerName, 'Leila');
      expect(saved.createdAt, c.createdAt);
    });
  });
}
