// Profile photos beyond Profile: the driver's photo on ride cards and
// the ride page, the other person's photo in the chat header and the inbox.
// The photo URL comes from rides_public.driver_avatar_url and from the
// conversation's user embeds (avatar_url); with none, initials are drawn.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_seat/design/design.dart';
import 'package:sure_seat/models/conversation.dart';
import 'package:sure_seat/models/ride.dart';

import 'support/fake_backend.dart';

void main() {
  const photo = 'https://example.com/storage/v1/object/public/avatars/d/a.png';

  test('a ride carries its driver\'s photo, or none', () {
    final withPhoto = Ride.fromJson({
      ...FakeData.rideOther,
      'driver_avatar_url': photo,
    });
    expect(withPhoto.driverAvatarUrl, photo);
    expect(Ride.fromJson(FakeData.rideOther).driverAvatarUrl, isNull);
  });

  test('a conversation gives each side the other one\'s photo', () {
    final thread = Conversation.fromJson({
      'id': 'c1',
      'ride_id': 'r1',
      'passenger_id': 'p1',
      'created_at': '2026-11-24T10:00:00Z',
      'ride': {
        'id': 'r1',
        'departure': 'Tunis',
        'destination': 'Sousse',
        'ride_date': '2026-11-25',
        'time': '07:30',
        'driver_id': 'd1',
        'driver_name': 'Sami',
        'driver': {'full_name': 'Sami', 'avatar_url': 'driver.png'},
      },
      'passenger': {'full_name': 'Amira', 'avatar_url': 'passenger.png'},
      'messages': const [],
    });
    expect(thread.otherAvatarUrl('p1'), 'driver.png');
    expect(thread.otherAvatarUrl('d1'), 'passenger.png');
    expect(thread.withId('c2').driverAvatarUrl, 'driver.png');
    expect(Conversation.selectColumns, contains('avatar_url'));
  });

  testWidgets('the ride card draws the driver\'s photo, initials while it '
      'loads or fails', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: RideCard(
            departureTime: '07:30',
            from: 'Tunis',
            to: 'Sousse',
            price: '8 DT',
            priceCaption: 'par place',
            driverName: 'Sami Ben Ali',
            driverAvatarUrl: photo,
            seatsLabel: '2 places',
            semanticLabel: 'Tunis Sousse',
          ),
        ),
      ),
    );
    final avatar = tester.widget<AppAvatar>(find.byType(AppAvatar));
    expect(avatar.imageUrl, photo);
    // The test HTTP client refuses every image: the initials stay.
    await tester.pump();
    expect(find.text('SA'), findsOneWidget);
  });
}
