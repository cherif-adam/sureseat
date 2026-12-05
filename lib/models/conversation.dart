/// A private thread between one passenger and the driver of one ride
/// (table `conversations`, migration 0004). Only those two people can read it.
///
/// [id] is null for a thread that nobody has written in yet: it is created in
/// the database with the first message.
class Conversation {
  final String? id;
  final String rideId;
  final String passengerId;
  final String passengerName;
  final String driverId;
  final String driverName;

  /// Profile photos (users.avatar_url), null when there is none.
  final String? passengerAvatarUrl;
  final String? driverAvatarUrl;
  final String departure;
  final String destination;
  final DateTime rideDate;
  final String rideTime;

  /// Latest booking of this passenger on this ride (pending, accepted,
  /// rejected, cancelled), or null when they never requested a seat.
  final String? bookingStatus;

  final String? lastMessage;
  final String? lastMessageSenderId;
  final DateTime? lastMessageAt;
  final DateTime createdAt;

  const Conversation({
    required this.id,
    required this.rideId,
    required this.passengerId,
    required this.passengerName,
    required this.driverId,
    required this.driverName,
    required this.departure,
    required this.destination,
    required this.rideDate,
    required this.rideTime,
    required this.createdAt,
    this.passengerAvatarUrl,
    this.driverAvatarUrl,
    this.bookingStatus,
    this.lastMessage,
    this.lastMessageSenderId,
    this.lastMessageAt,
  });

  /// Columns to select so that [Conversation.fromJson] has everything:
  /// the ride (with its driver's profile), the passenger's profile and the
  /// messages (callers limit them to the latest one).
  // l10n-ignore-start: a query, not text
  static const selectColumns =
      'id, ride_id, passenger_id, created_at, '
      'ride:rides(id, departure, destination, ride_date, time, driver_id, '
      'driver_name, driver:users(full_name, avatar_url)), '
      'passenger:users(full_name, avatar_url), '
      'messages(content, created_at, sender_id)';
  // l10n-ignore-end

  factory Conversation.fromJson(
    Map<String, dynamic> json, {
    String? bookingStatus,
  }) {
    final ride = json['ride'] as Map<String, dynamic>;
    final driver = ride['driver'] as Map<String, dynamic>?;
    final passenger = json['passenger'] as Map<String, dynamic>?;
    final messages = (json['messages'] as List?) ?? const [];
    final last = messages.isEmpty
        ? null
        : messages.first as Map<String, dynamic>;
    return Conversation(
      id: json['id'] as String?,
      rideId: ride['id'] as String,
      passengerId: json['passenger_id'] as String,
      // Empty when the profile has no name: screens show "Passager".
      passengerName: passenger?['full_name'] as String? ?? '',
      driverId: ride['driver_id'] as String? ?? '',
      driverName:
          driver?['full_name'] as String? ??
          ride['driver_name'] as String? ??
          '',
      passengerAvatarUrl: passenger?['avatar_url'] as String?,
      driverAvatarUrl: driver?['avatar_url'] as String?,
      departure: ride['departure'] as String,
      destination: ride['destination'] as String,
      rideDate: DateTime.parse(ride['ride_date'] as String),
      rideTime: ride['time'] as String? ?? '',
      bookingStatus: bookingStatus,
      lastMessage: last?['content'] as String?,
      lastMessageSenderId: last?['sender_id'] as String?,
      lastMessageAt: last == null
          ? null
          : DateTime.parse(last['created_at'] as String).toLocal(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String).toLocal()
          : DateTime.now(),
    );
  }

  /// A thread nobody has written in yet, built from a ride row (same shape
  /// as the `ride` embed in [selectColumns]).
  factory Conversation.notStarted({
    required Map<String, dynamic> ride,
    required String passengerId,
    required String passengerName,
    String? passengerAvatarUrl,
    String? bookingStatus,
  }) => Conversation.fromJson({
    'id': null,
    'passenger_id': passengerId,
    'created_at': null,
    'ride': ride,
    'passenger': {'full_name': passengerName, 'avatar_url': passengerAvatarUrl},
    'messages': const [],
  }, bookingStatus: bookingStatus);

  Conversation withId(String newId) => Conversation(
    id: newId,
    rideId: rideId,
    passengerId: passengerId,
    passengerName: passengerName,
    driverId: driverId,
    driverName: driverName,
    passengerAvatarUrl: passengerAvatarUrl,
    driverAvatarUrl: driverAvatarUrl,
    departure: departure,
    destination: destination,
    rideDate: rideDate,
    rideTime: rideTime,
    createdAt: createdAt,
    bookingStatus: bookingStatus,
    lastMessage: lastMessage,
    lastMessageSenderId: lastMessageSenderId,
    lastMessageAt: lastMessageAt,
  );

  bool isDriver(String? userId) => userId != null && userId == driverId;

  /// The person [userId] is talking to; empty when their profile has no
  /// name (screens use `otherPartyName` in lib/core/labels.dart).
  String otherName(String? userId) =>
      isDriver(userId) ? passengerName : driverName;

  /// The photo of the person [userId] is talking to, or null.
  String? otherAvatarUrl(String? userId) =>
      isDriver(userId) ? passengerAvatarUrl : driverAvatarUrl;

  /// Most recent activity, for sorting lists.
  DateTime get sortTime => lastMessageAt ?? createdAt;
}
