import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';

/// The signed-in app: five tabs (Search · Publish · My trips · Messages ·
/// Profile) over [shell], whose branches keep their own pages and scroll
/// positions.
///
/// Android back: a page pushed in a tab pops first (go_router asks the
/// tab's navigator); on another tab's first page, back returns to Search;
/// on Search the system closes the app with its back-to-home animation.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const searchTab = 0;

  /// Tapping the current tab again goes back to its first page.
  void _select(int index) =>
      shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return PopScope(
      canPop: shell.currentIndex == searchTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(searchTab);
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: AppNavigationBar(
          selectedIndex: shell.currentIndex,
          onSelected: _select,
          destinations: [
            AppNavDestination(
              key: const Key('nav_search'),
              icon: Icons.search_outlined,
              selectedIcon: Icons.search,
              label: loc.navSearch,
            ),
            AppNavDestination(
              key: const Key('nav_publish'),
              icon: Icons.add,
              selectedIcon: Icons.add,
              label: loc.navPublish,
              emphasized: true,
            ),
            AppNavDestination(
              key: const Key('nav_trips'),
              icon: Icons.route_outlined,
              selectedIcon: Icons.route,
              label: loc.navTrips,
            ),
            AppNavDestination(
              key: const Key('nav_messages'),
              icon: Icons.chat_bubble_outline,
              selectedIcon: Icons.chat_bubble,
              label: loc.navMessages,
              // Unread counts are not wired yet, so the badge stays hidden.
              badgeCount: null,
            ),
            AppNavDestination(
              key: const Key('nav_profile'),
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              label: loc.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
