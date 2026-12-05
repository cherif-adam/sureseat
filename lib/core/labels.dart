/// Labels the data layer leaves to the screens, in the user's language.
library;

import '../l10n/app_localizations.dart';
import '../models/conversation.dart';
import '../models/ride.dart';

/// A booking status ('pending', 'accepted'...) as shown on rows and cards.
String bookingStatusLabel(AppLocalizations loc, String? status) =>
    switch (status) {
      'pending' => loc.statusPending,
      'accepted' => loc.statusAccepted,
      'rejected' => loc.statusRejected,
      'cancelled' => loc.statusCancelled,
      'expired' => loc.statusExpired,
      'completed' => loc.statusCompleted,
      _ => loc.statusNoBooking,
    };

/// The other person in a conversation, "Passager" or "Conducteur" when
/// their profile has no name, "Compte supprimé" when the driver deleted
/// their account.
String otherPartyName(
  AppLocalizations loc,
  Conversation c,
  String? currentUserId,
) {
  if (c.driverId.isEmpty) return loc.deletedAccount;
  final name = c.otherName(currentUserId).trim();
  if (name.isNotEmpty) return name;
  // The driver talks to a passenger, and the other way round.
  return c.isDriver(currentUserId) ? loc.rolePassenger : loc.roleDriver;
}

/// Why Accept is off on a pending request: the ride is full, or has fewer
/// free seats than the request asks for.
String seatsShortLabel(AppLocalizations loc, int freeSeats) =>
    freeSeats <= 0 ? loc.rideFullHint : loc.seatsShortHint;

/// A ready-made cancellation reason in the reader's language. Unknown codes
/// (a newer app wrote them) read "Other".
String cancelReasonLabel(AppLocalizations loc, String code) => switch (code) {
  'schedule_change' => loc.reasonScheduleChange,
  'car_breakdown' => loc.reasonCarBreakdown,
  'other_transport' => loc.reasonOtherTransport,
  'account_deleted' => loc.reasonAccountDeleted,
  _ => loc.reasonOther,
};

/// What a cancellation says about why: the reason in the reader's language,
/// then the free text; rows written before codes existed (migration 0006)
/// show their stored text as is. Null when nothing was given.
String? cancelReasonText(AppLocalizations loc, String? code, String? text) {
  final free = text?.trim();
  final hasText = free != null && free.isNotEmpty;
  if (code == null) return hasText ? free : null;
  final label = cancelReasonLabel(loc, code);
  return hasText ? loc.reasonWithDetails(label, free) : label;
}

/// A ride's driver as shown: their name, or "Compte supprimé" once they
/// deleted their account.
String driverLabel(AppLocalizations loc, Ride ride) =>
    ride.driverDeleted || ride.driverName.trim().isEmpty
    ? loc.deletedAccount
    : ride.driverName;
