import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/locale_controller.dart';

/// One tab of [AppBottomNav]; [labelKey] is an i18n key (see `app_strings.dart`).
class AppNavTab {
  const AppNavTab({required this.icon, required this.selectedIcon, required this.labelKey});

  final IconData icon;
  final IconData selectedIcon;
  final String labelKey;
}

/// Bottom navigation shared by every role shell. Each shell only supplies its
/// own [tabs], so layout, safe-area and active-state behaviour stay identical
/// across roles.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.navigationShell, required this.tabs});

  final StatefulNavigationShell navigationShell;
  final List<AppNavTab> tabs;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: navigationShell.currentIndex,
      onDestinationSelected: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      ),
      destinations: [
        for (final tab in tabs)
          NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selectedIcon), label: context.tr(tab.labelKey)),
      ],
    );
  }
}
