import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../design/design.dart';
import '../design/gallery/component_gallery.dart';
import '../models/conversation.dart';
import '../models/ride.dart';
import '../providers/auth_controller.dart';
import '../screens/blocked_users_screen.dart';
import '../screens/booking_requests_screen.dart';
import '../screens/chat_screen.dart';
import '../screens/delete_account_screen.dart';
import '../screens/edit_profile_screen.dart';
import '../screens/find_ride_screen.dart';
import '../screens/inbox_screen.dart';
import '../screens/login_screen.dart';
import '../screens/offer_ride_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/register_screen.dart';
import '../screens/ride_conversations_screen.dart';
import '../screens/ride_details_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/trips_screen.dart';
import 'app_nav.dart';
import 'main_shell.dart';

/// The app's routes. The native splash is the only splash: the
/// redirect sends the first frame to Search when a session exists, to
/// Login otherwise, and back to Login whenever the session ends ([auth]
/// notifies), whatever the screen.
GoRouter buildAppRouter({required AuthController auth}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  late final GoRouter router;

  // Pages opened from several tabs. They cover the tab bar (root
  // navigator), and their path keeps the tab they came from underneath.
  List<RouteBase> detailRoutes() => [
    GoRoute(
      path: 'chat/:rideId/:passengerId',
      parentNavigatorKey: rootKey,
      builder: (context, state) => ChatScreen(
        rideId: state.pathParameters['rideId']!,
        passengerId: state.pathParameters['passengerId']!,
        preview: state.extra is Conversation
            ? state.extra! as Conversation
            : null,
      ),
    ),
    GoRoute(
      path: 'ride/:rideId',
      parentNavigatorKey: rootKey,
      builder: (context, state) => RideDetailsScreen(
        rideId: state.pathParameters['rideId']!,
        initial: state.extra is Ride ? state.extra! as Ride : null,
      ),
    ),
    GoRoute(
      path: 'rides/:rideId/messages',
      parentNavigatorKey: rootKey,
      builder: (context, state) => RideConversationsScreen(
        rideId: state.pathParameters['rideId']!,
        ride: state.extra is Ride ? state.extra! as Ride : null,
      ),
    ),
  ];

  Page<void> fadeThrough(GoRouterState state, Widget child) =>
      CustomTransitionPage<void>(
        key: state.pageKey,
        transitionDuration: AppMotion.slow,
        reverseTransitionDuration: AppMotion.slow,
        transitionsBuilder: fadeThroughPage,
        child: child,
      );

  router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: AppPaths.search,
    refreshListenable: auth,
    redirect: (context, state) {
      final atLogin = state.matchedLocation.startsWith(AppPaths.login);
      if (!auth.isSignedIn) return atLogin ? null : AppPaths.login;
      return atLogin ? AppPaths.search : null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppPaths.search),
      GoRoute(
        path: AppPaths.login,
        pageBuilder: (context, state) => fadeThrough(
          state,
          LoginScreen(sessionExpired: auth.sessionExpired),
        ),
        routes: [
          GoRoute(
            path: 'register',
            builder: (context, state) => const RegisterScreen(),
          ),
        ],
      ),
      StatefulShellRoute(
        pageBuilder: (context, state, shell) =>
            fadeThrough(state, MainShell(shell: shell)),
        navigatorContainerBuilder: (context, shell, children) =>
            FadeThroughStack(index: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppPaths.search,
                builder: (context, state) => const FindRideScreen(),
                routes: detailRoutes(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppPaths.publish,
                builder: (context, state) => const OfferRideScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppPaths.trips,
                builder: (context, state) => TripsScreen(
                  driver: state.uri.queryParameters['role'] == 'driver',
                  onRoleChanged: (driver) =>
                      router.go(AppPaths.tripsAs(driver: driver)),
                ),
                routes: [
                  GoRoute(
                    path: 'requests',
                    builder: (context, state) => const BookingRequestsScreen(),
                  ),
                  ...detailRoutes(),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppPaths.messages,
                builder: (context, state) => const InboxScreen(),
                routes: detailRoutes(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppPaths.profile,
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => EditProfileScreen(
                      currentName: state.extra is String
                          ? state.extra! as String
                          : '',
                    ),
                  ),
                  GoRoute(
                    path: 'delete-account',
                    builder: (context, state) => const DeleteAccountScreen(),
                  ),
                  GoRoute(
                    path: 'blocked',
                    builder: (context, state) => const BlockedUsersScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    builder: (context, state) => const SettingsScreen(),
                  ),
                  if (kDebugMode)
                    GoRoute(
                      path: 'design-system',
                      builder: (context, state) =>
                          const ComponentGalleryScreen(),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  return router;
}
