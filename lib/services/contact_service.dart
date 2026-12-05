import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/app_error.dart';

/// The user's private phone number (`user_contacts`, migration 0006) and
/// the numbers shared on a ride after acceptance (`ride_contacts`).
///
/// A number is a Tunisian mobile stored as `+216XXXXXXXX`; only its owner
/// reads it directly, and the database shows it to the other side of an
/// accepted or completed booking only.
class ContactService {
  ContactService({SupabaseClient? client})
    : _supabase = client ?? Supabase.instance.client;

  final SupabaseClient _supabase;

  /// The signed-in user's number, or null if they gave none.
  Future<String?> getMyPhone() => guard('Load phone', () async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await _supabase
        .from('user_contacts')
        .select('phone')
        .eq('user_id', uid)
        .maybeSingle();
    return row?['phone'] as String?;
  });

  /// Saves [phone] (already normalized by [normalizePhone]) or, when null,
  /// removes the user's number.
  Future<void> saveMyPhone(String? phone) => guard('Save phone', () async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return;
    if (phone == null) {
      await _supabase.from('user_contacts').delete().eq('user_id', uid);
    } else {
      await _supabase.from('user_contacts').upsert({
        'user_id': uid,
        'phone': phone,
      }, onConflict: 'user_id');
    }
  });

  /// The signed-in user's car plate (private, migration 0007), or null.
  Future<String?> getMyPlate() => guard('Load plate', () async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await _supabase
        .from('vehicle_plates')
        .select('plate')
        .eq('user_id', uid)
        .maybeSingle();
    return row?['plate'] as String?;
  });

  /// Saves the plate or, when null or empty, removes it.
  Future<void> saveMyPlate(String? plate) => guard('Save plate', () async {
    final uid = _supabase.auth.currentUser?.id;
    if (uid == null) return;
    final text = plate?.trim() ?? '';
    if (text.isEmpty) {
      await _supabase.from('vehicle_plates').delete().eq('user_id', uid);
    } else {
      await _supabase.from('vehicle_plates').upsert({
        'user_id': uid,
        'plate': text,
      }, onConflict: 'user_id');
    }
  });

  /// The driver's plate for a passenger accepted on [rideId], or null
  /// (`ride_driver_plate`, migration 0007).
  Future<String?> rideDriverPlate(String rideId) =>
      guard('Ride plate', () async {
        final plate = await _supabase.rpc<dynamic>(
          'ride_driver_plate',
          params: {'p_ride_id': rideId},
        );
        return plate is String ? plate : null;
      });

  /// The numbers shown to the signed-in user on [rideId], by user id: the
  /// driver's for an accepted passenger, the accepted passengers' for the
  /// driver. Users without a number are absent.
  Future<Map<String, String>> rideContacts(String rideId) =>
      guard('Ride contacts', () async {
        final rows = await _supabase.rpc(
          'ride_contacts',
          params: {'p_ride_id': rideId},
        );
        return {
          for (final row in (rows as List).cast<Map<String, dynamic>>())
            row['user_id'] as String: row['phone'] as String,
        };
      });
}

/// `+216XXXXXXXX` for a Tunisian mobile number typed in any usual way
/// (spaces, dashes, 216 / 00216 / +216 prefix, Arabic-Indic digits), or
/// null. Same rule as the database's `private.tn_mobile` (0006): 8 digits
/// starting with 2, 4, 5 or 9.
String? normalizePhone(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final digits = StringBuffer();
  for (final ch in input.split('')) {
    final i = arabic.indexOf(ch);
    if (i >= 0) {
      digits.write(i);
    } else if (RegExp(r'[0-9]').hasMatch(ch)) {
      digits.write(ch);
    }
  }
  final m = RegExp(
    r'^(?:00216|216)?([2459][0-9]{7})$',
  ).firstMatch(digits.toString());
  return m == null ? null : '+216${m.group(1)}';
}

/// "+216 22 123 456": a stored number, grouped for reading.
String formatPhone(String phone) {
  final local = phone.startsWith('+216') ? phone.substring(4) : phone;
  if (local.length != 8) return phone;
  return '+216 ${local.substring(0, 2)} ${local.substring(2, 5)} '
      '${local.substring(5)}';
}

/// The dialer for [phone].
Uri callUri(String phone) => Uri(scheme: 'tel', path: phone);

/// A WhatsApp chat with [phone]: `https://wa.me/216XXXXXXXX` (digits only).
Uri whatsAppUri(String phone) =>
    Uri.https('wa.me', '/${phone.replaceAll(RegExp(r'[^0-9]'), '')}');
