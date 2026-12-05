import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../models/conversation.dart';
import '../models/ride.dart';

/// The app's locations. Paths, not screens, so push notifications can
/// open any of them: a conversation is `/messages/chat/<ride>/<passenger>`,
/// the driver's booking requests `/trips/requests`.
abstract final class AppPaths {
  static const login = '/login';
  static const register = '/login/register';
  static const search = '/search';
  static const publish = '/publish';
  static const trips = '/trips';
  static const messages = '/messages';
  static const profile = '/profile';
  static const bookingRequests = '/trips/requests';
  static const editProfile = '/profile/edit';
  static const deleteAccount = '/profile/delete-account';
  static const blockedUsers = '/profile/blocked';
  static const settings = '/profile/settings';
  static const designSystem = '/profile/design-system';

  /// My trips on the passenger or the driver side.
  static String tripsAs({required bool driver}) =>
      '$trips?role=${driver ? 'driver' : 'passenger'}';

  /// A private conversation, over the tab [base] it was opened from.
  static String chat(
    String rideId,
    String passengerId, {
    String base = messages,
  }) => '$base/chat/$rideId/$passengerId';

  /// A ride's details page, over the tab [base].
  static String ride(String rideId, {String base = search}) =>
      '$base/ride/$rideId';

  /// A driver's conversations about one ride, over the tab [base].
  static String rideMessages(String rideId, {String base = trips}) =>
      '$base/rides/$rideId/messages';
}

/// Navigation actions shared by screens.
abstract final class AppNav {
  /// The tab the caller is in, so a page opened from it returns to it.
  static String _tabBase(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    for (final base in const [
      AppPaths.search,
      AppPaths.trips,
      AppPaths.messages,
    ]) {
      if (path == base || path.startsWith('$base/')) return base;
    }
    return AppPaths.messages;
  }

  /// The private conversation of [passengerId] about [rideId].
  static Future<void> openChat(
    BuildContext context, {
    required String rideId,
    required String passengerId,
    Conversation? preview,
  }) => context.push(
    AppPaths.chat(rideId, passengerId, base: _tabBase(context)),
    extra: preview,
  );

  /// [ride]'s details page (the ride is shown at once, then refreshed).
  static Future<void> openRide(BuildContext context, Ride ride) => context.push(
    AppPaths.ride(ride.id, base: _tabBase(context)),
    extra: ride,
  );

  /// The conversations of the driver's [ride].
  static Future<void> openRideMessages(BuildContext context, Ride ride) =>
      context.push(
        AppPaths.rideMessages(ride.id, base: _tabBase(context)),
        extra: ride,
      );

  /// The booking requests on the driver's rides.
  static Future<void> openBookingRequests(BuildContext context) =>
      context.push(AppPaths.bookingRequests);

  /// Edits the name; true when it was saved.
  static Future<bool?> openEditProfile(BuildContext context, String name) =>
      context.push<bool>(AppPaths.editProfile, extra: name);

  /// Settings → Blocked users.
  static Future<void> openBlockedUsers(BuildContext context) =>
      context.push(AppPaths.blockedUsers);

  /// Settings → Delete account.
  static Future<void> openDeleteAccount(BuildContext context) =>
      context.push(AppPaths.deleteAccount);

  /// Profile → Settings.
  static Future<void> openSettings(BuildContext context) =>
      context.push(AppPaths.settings);

  /// Switches to My trips on one side.
  static void showTrips(BuildContext context, {required bool driver}) =>
      context.go(AppPaths.tripsAs(driver: driver));

  static void openRegister(BuildContext context) =>
      context.push(AppPaths.register);
}
