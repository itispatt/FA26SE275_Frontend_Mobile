import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../shared/widgets/app_bottom_nav.dart';

/// Customer tabs around the AI Scan hero action: Home, Recipes, [AI Scan], Shop, Profile.
/// Cart lives behind the AppBar cart icon instead of a tab — see [CustomerShell].
/// Exported (not `_`-private) so screens pushed outside the shell, like
/// cart, can render the identical [AppBottomNav] instead of a lookalike.
const customerTabs = [
  AppNavTab(icon: Icons.home_outlined, selectedIcon: Icons.home, labelKey: 'nav.home'),
  AppNavTab(icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book, labelKey: 'nav.recipes'),
  AppNavTab(icon: Icons.storefront_outlined, selectedIcon: Icons.storefront, labelKey: 'nav.shop'),
  AppNavTab(icon: Icons.person_outlined, selectedIcon: Icons.person, labelKey: 'nav.profile'),
];

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTabSelected: (index) => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex),
        tabs: customerTabs,
      ),
    );
  }
}
