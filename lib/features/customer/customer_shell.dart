import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../shared/widgets/app_bottom_nav.dart';

/// Customer tabs: Home, Recipes, Shop, Cart, Profile.
const _customerTabs = [
  AppNavTab(icon: Icons.home_outlined, selectedIcon: Icons.home, labelKey: 'nav.home'),
  AppNavTab(icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book, labelKey: 'nav.recipes'),
  AppNavTab(icon: Icons.storefront_outlined, selectedIcon: Icons.storefront, labelKey: 'nav.shop'),
  AppNavTab(icon: Icons.shopping_cart_outlined, selectedIcon: Icons.shopping_cart, labelKey: 'nav.cart'),
  AppNavTab(icon: Icons.person_outlined, selectedIcon: Icons.person, labelKey: 'nav.profile'),
];

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(navigationShell: navigationShell, tabs: _customerTabs),
    );
  }
}
