import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';
import '../core/legal.dart';
import '../models/app_user.dart';

/// Sign-up, sign-in and the user's own profile row.
///
/// Every method throws an [AppException] on failure (see app_error.dart);
/// sign-in state for the whole app is followed by `AuthController`.
class AuthService {
  AuthService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// Creates the account. The public.users profile row is created by the
  /// database trigger `on_auth_user_created` from the 'full_name' metadata;
  /// the app never inserts it. The terms version and the 18+ confirmation
  /// go in the same metadata (stored on the profile from migration 0007).
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    required bool adultConfirmed,
  }) => guard(
    'Sign-up',
    () => _supabase.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        'terms_version': Legal.termsVersion,
        'adult_confirmed': adultConfirmed,
      },
    ),
  );

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) => guard(
    'Sign-in',
    () => _supabase.auth.signInWithPassword(email: email, password: password),
  );

  User? get currentUser => _supabase.auth.currentUser;

  /// Signs the current user in again with [password] (a fresh sign-in is
  /// what `delete_my_account` requires). A wrong password throws
  /// [AppErrorKind.validation].
  Future<void> reauthenticate(String password) => guard(
    'Re-authenticate',
    () async {
      final email = _supabase.auth.currentUser?.email;
      if (email == null) throw AuthSessionMissingException();
      await _supabase.auth.signInWithPassword(email: email, password: password);
    },
  );

  /// Deletes the signed-in account and everything that cascades from it
  /// (migration 0006). Throws code `SS007` when the last sign-in is more
  /// than 10 minutes old: call [reauthenticate] first.
  Future<void> deleteMyAccount() =>
      guard('Delete account', () => _supabase.rpc<void>('delete_my_account'));

  /// Everything stored about the signed-in user, as one JSON document
  /// (`export_my_data`, migration 0006).
  Future<Map<String, dynamic>> exportMyData() => guard('Export data', () async {
    final data = await _supabase.rpc<dynamic>('export_my_data');
    if (data is Map<String, dynamic>) return data;
    throw const AppException(AppErrorKind.notFound);
  });

  /// The profile row of [userId]. Throws [AppErrorKind.notFound] if the row
  /// is missing (the sign-up trigger always creates it).
  Future<AppUser> getUserProfile(String userId) =>
      guard('Load profile', () async {
        final data = await _supabase
            .from('users')
            .select()
            .eq('id', userId)
            .single();
        return AppUser.fromJson(data);
      });

  Future<void> updateUserProfile(String userId, String fullName) =>
      guard('Update profile', () async {
        await _supabase
            .from('users')
            .update({'full_name': fullName})
            .eq('id', userId);
      });

  /// The public profile fields of migration 0007 (shown to signed-in
  /// users like the name). An empty text clears the field.
  Future<void> updateProfileDetails(
    String userId, {
    required String bio,
    required String vehicleModel,
    required String vehicleColour,
  }) => guard('Update profile details', () async {
    String? orNull(String v) => v.trim().isEmpty ? null : v.trim();
    await _supabase
        .from('users')
        .update({
          'bio': orNull(bio),
          'vehicle_model': orNull(vehicleModel),
          'vehicle_colour': orNull(vehicleColour),
        })
        .eq('id', userId);
  });
}
