import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';
import '../models/conversation.dart';
import '../models/message.dart';

/// Private 1-to-1 conversations: one thread per (ride, passenger), visible
/// only to that passenger and the ride's driver (enforced by RLS, 0004).
///
/// Every method throws an [AppException] (app_error.dart) to the caller,
/// which shows it; nothing is swallowed.
class ChatService {
  ChatService({SupabaseClient? client})
    : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  /// Every conversation the signed-in user takes part in (as passenger or as
  /// driver), newest activity first. With [rideId], only that ride's threads.
  Future<List<Conversation>> myConversations({
    String? rideId,
  }) => guard('Load conversations', () async {
    var query = _db.from('conversations').select(Conversation.selectColumns);
    if (rideId != null) query = query.eq('ride_id', rideId);
    final rows = await query
        .order('created_at', referencedTable: 'messages', ascending: false)
        .limit(1, referencedTable: 'messages');
    final statuses = await _bookingStatuses(
      rows.map((r) => r['ride_id'] as String).toSet().toList(),
    );
    final conversations =
        rows
            .map(
              (r) => Conversation.fromJson(
                r,
                bookingStatus: statuses[_key(r['ride_id'], r['passenger_id'])],
              ),
            )
            .toList()
          ..sort((a, b) => b.sortTime.compareTo(a.sortTime));
    return conversations;
  });

  /// The thread between [passengerId] and the driver of [rideId]. When
  /// nobody has written yet, returns it with a null id (see [startThread]).
  Future<Conversation> openThread({
    required String rideId,
    required String passengerId,
  }) => guard('Open conversation', () async {
    final statuses = await _bookingStatuses([rideId]);
    final status = statuses[_key(rideId, passengerId)];
    final rows = await _db
        .from('conversations')
        .select(Conversation.selectColumns)
        .eq('ride_id', rideId)
        .eq('passenger_id', passengerId)
        .order('created_at', referencedTable: 'messages', ascending: false)
        .limit(1, referencedTable: 'messages');
    if (rows.isNotEmpty) {
      return Conversation.fromJson(rows.first, bookingStatus: status);
    }
    final ride = await _db
        .from('rides')
        .select(
          'id, departure, destination, ride_date, time, driver_id, '
          'driver_name, driver:users(full_name, avatar_url)',
        )
        .eq('id', rideId)
        .single();
    final passenger = await _db
        .from('users')
        .select('full_name, avatar_url')
        .eq('id', passengerId)
        .maybeSingle();
    return Conversation.notStarted(
      ride: ride,
      passengerId: passengerId,
      passengerName: passenger?['full_name'] as String? ?? '',
      passengerAvatarUrl: passenger?['avatar_url'] as String?,
      bookingStatus: status,
    );
  });

  /// Creates the thread (or returns its id if it was created meanwhile).
  /// Allowed for the passenger on someone else's ride, and for the driver
  /// with a passenger who has a booking on the ride.
  Future<String> startThread({
    required String rideId,
    required String passengerId,
  }) => guard('Start conversation', () async {
    try {
      final row = await _db
          .from('conversations')
          .insert({'ride_id': rideId, 'passenger_id': passengerId})
          .select('id')
          .single();
      return row['id'] as String;
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow; // 23505 = already exists
      final row = await _db
          .from('conversations')
          .select('id')
          .eq('ride_id', rideId)
          .eq('passenger_id', passengerId)
          .single();
      return row['id'] as String;
    }
  });

  /// Messages of one thread, newest first, updated live.
  Stream<List<Message>> listenToMessages(String conversationId) {
    return guardStream(
      'Messages',
      _db
          .from('messages')
          .stream(primaryKey: ['id'])
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: false)
          .map((rows) => rows.map(Message.fromJson).toList()),
    );
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String content,
  }) => guard('Send message', () async {
    await _db.from('messages').insert({
      'conversation_id': conversationId,
      'sender_id': senderId,
      'content': content,
    });
  });

  /// Number of threads per ride, for the "Messages · n" button on a
  /// driver's own rides.
  Future<Map<String, int>> threadCounts(List<String> rideIds) => guard(
    'Count conversations',
    () async {
      if (rideIds.isEmpty) return {};
      final rows = await _db
          .from('conversations')
          .select('ride_id')
          .inFilter('ride_id', rideIds);
      final counts = <String, int>{};
      for (final r in rows) {
        counts.update(r['ride_id'] as String, (n) => n + 1, ifAbsent: () => 1);
      }
      return counts;
    },
  );

  /// Calls [onChange] when a message or a thread the user can see is added
  /// (Realtime applies the same RLS rules). Stop with [stopWatching].
  RealtimeChannel watchConversations(void Function() onChange) {
    return _db
        .channel('conversations-${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (_) => onChange(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'conversations',
          callback: (_) => onChange(),
        )
        .subscribe();
  }

  Future<void> stopWatching(RealtimeChannel channel) =>
      _db.removeChannel(channel);

  /// Latest booking status per (ride, passenger) among the bookings the user
  /// can see: their own, and those on rides they drive.
  Future<Map<String, String>> _bookingStatuses(List<String> rideIds) async {
    if (rideIds.isEmpty) return {};
    final rows = await _db
        .from('bookings')
        .select('ride_id, passenger_id, status, created_at')
        .inFilter('ride_id', rideIds)
        .order('created_at', ascending: true);
    return {
      for (final b in rows)
        _key(b['ride_id'], b['passenger_id']): b['status'] as String,
    };
  }

  static String _key(Object? rideId, Object? passengerId) =>
      '$rideId|$passengerId';
}
