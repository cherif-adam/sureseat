import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';

/// Why a report is filed: `reports.reason` (migration 0007).
enum ReportReason {
  spam('spam'),
  harassment('harassment'),
  inappropriate('inappropriate'),
  dangerousDriving('dangerous_driving'),
  noShow('no_show'),
  fakeProfile('fake_profile'),
  scam('scam'),
  other('other');

  const ReportReason(this.code);

  /// The value stored in the database.
  final String code;
}

/// Someone the signed-in user blocked.
class BlockedUser {
  const BlockedUser({
    required this.id,
    required this.name,
    this.since,
    this.avatarUrl,
  });

  final String id;

  /// Empty when the profile is gone (deleted account).
  final String name;
  final DateTime? since;

  /// The profile photo, if any.
  final String? avatarUrl;
}

/// Blocks and reports (migration 0007). A block cuts both ways on the
/// server: no seat request, acceptance, thread, message, phone or plate
/// between the two people; the blocked person isn't told. A report goes to
/// Adam's moderation list (supabase/queries/moderation/).
class TrustService {
  TrustService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Blocks [userId]. Blocking someone already blocked is not an error.
  Future<void> block(String userId) => guard('Block user', () async {
    try {
      await _supabase.from('blocks').insert({'blocked_id': userId});
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow; // already blocked
    }
  });

  Future<void> unblock(String userId) => guard(
    'Unblock user',
    () => _supabase.from('blocks').delete().eq('blocked_id', userId),
  );

  /// The ids of the users the signed-in user blocked (Search hides their
  /// rides).
  Future<Set<String>> blockedIds() => guard('Blocked ids', () async {
    final rows = await _supabase.from('blocks').select('blocked_id');
    return {for (final row in rows) row['blocked_id'] as String};
  });

  /// The users the signed-in user blocked, newest first, with their names.
  Future<List<BlockedUser>> blockedUsers() => guard('Blocked users', () async {
    final rows = await _supabase
        .from('blocks')
        .select('blocked_id, created_at')
        .order('created_at', ascending: false);
    final ids = [for (final row in rows) row['blocked_id'] as String];
    if (ids.isEmpty) return const <BlockedUser>[];
    final profiles = await _supabase
        .from('users')
        .select('id, full_name, avatar_url')
        .inFilter('id', ids);
    final names = {
      for (final p in profiles)
        p['id'] as String: p['full_name'] as String? ?? '',
    };
    final photos = {
      for (final p in profiles) p['id'] as String: p['avatar_url'] as String?,
    };
    return [
      for (final row in rows)
        BlockedUser(
          id: row['blocked_id'] as String,
          name: names[row['blocked_id']] ?? '',
          since: DateTime.tryParse('${row['created_at']}'),
          avatarUrl: photos[row['blocked_id']],
        ),
    ];
  });

  /// Files a report about a user, a ride and/or a message (at least one).
  /// The server refuses an 11th report in 24 hours (SS006).
  Future<void> report({
    String? userId,
    String? rideId,
    String? messageId,
    required ReportReason reason,
    String? details,
  }) => guard('Report', () async {
    final text = details?.trim() ?? '';
    await _supabase.from('reports').insert({
      'reported_user_id': ?userId,
      'ride_id': ?rideId,
      'message_id': ?messageId,
      'reason': reason.code,
      if (text.isNotEmpty) 'details': text,
    });
  });
}
