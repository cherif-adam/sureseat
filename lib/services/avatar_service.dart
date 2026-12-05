import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';

/// The profile photo: one file, `avatars/<user id>/avatar`, in the public
/// Storage bucket made in the dashboard (docs/setup/avatars-storage.md).
/// users.avatar_url holds its public URL with a version, so a new photo
/// isn't hidden by a cached old one.
class AvatarService {
  AvatarService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  static const bucket = 'avatars';

  /// The bucket's limits (dashboard settings).
  static const maxBytes = 2 * 1024 * 1024;
  static const types = {'image/jpeg', 'image/png', 'image/webp'};

  /// The type of a picked file from its name, or null when the bucket
  /// would refuse it.
  static String? typeOf(String fileName, {String? reported}) {
    if (reported != null && types.contains(reported)) return reported;
    final name = fileName.toLowerCase();
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    return null;
  }

  /// Uploads [bytes] as the user's photo (replacing the old one) and saves
  /// its URL on the profile. Returns the URL.
  Future<String> upload(Uint8List bytes, String contentType) =>
      guard('Upload photo', () async {
        final uid = _supabase.auth.currentUser!.id;
        final path = '$uid/avatar';
        await _supabase.storage
            .from(bucket)
            .uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: contentType, upsert: true),
            );
        final url =
            '${_supabase.storage.from(bucket).getPublicUrl(path)}'
            '?v=${DateTime.now().millisecondsSinceEpoch}';
        await _supabase.from('users').update({'avatar_url': url}).eq('id', uid);
        return url;
      });

  /// Removes the photo and clears the profile's URL.
  Future<void> remove() => guard('Remove photo', () async {
    await _deleteFiles();
    final uid = _supabase.auth.currentUser!.id;
    await _supabase.from('users').update({'avatar_url': null}).eq('id', uid);
  });

  /// Deletes every file in the user's folder, before the account itself is
  /// deleted (a Storage file isn't removed with the account).
  Future<void> deleteAllFiles() => guard('Delete photos', _deleteFiles);

  Future<void> _deleteFiles() async {
    final uid = _supabase.auth.currentUser!.id;
    final files = await _supabase.storage.from(bucket).list(path: uid);
    if (files.isEmpty) return;
    await _supabase.storage.from(bucket).remove([
      for (final f in files) '$uid/${f.name}',
    ]);
  }
}
