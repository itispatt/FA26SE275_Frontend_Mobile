import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../shared/widgets/app_bottom_nav.dart';

/// Customer tabs around the AI Scan hero action: Home, Recipes, [AI Scan], Shop, Profile.
/// Cart lives behind the AppBar cart icon instead of a tab — see [CustomerShell].
/// Exported (not `_`-private) so screens pushed outside the shell, like
/// cart, can render the identical [AppBottomNav] instead of a lookalike.
const customerTabs = [
  AppNavTab(icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Trang chủ'),
  AppNavTab(icon: Icons.menu_book_outlined, selectedIcon: Icons.menu_book, label: 'Công thức'),
  AppNavTab(icon: Icons.storefront_outlined, selectedIcon: Icons.storefront, label: 'Cửa hàng'),
  // The notifications screen is reached from the profile tab.
  AppNavTab(icon: Icons.person_outlined, selectedIcon: Icons.person, label: 'Hồ sơ', showsUnreadNotifications: true),
];

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  static const _exitWindow = Duration(seconds: 2);

  /// Running while a second Back on Home would leave the app.
  Timer? _exitTimer;

  StatefulNavigationShell get navigationShell => widget.navigationShell;

  @override
  void dispose() {
    _exitTimer?.cancel();
    super.dispose();
  }

  void _handleBack() {
    if (navigationShell.currentIndex != 0) {
      navigationShell.goBranch(0);
    } else if (_exitTimer?.isActive ?? false) {
      SystemNavigator.pop();
    } else {
      _exitTimer = Timer(_exitWindow, () {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhấn lần nữa để thoát'), duration: _exitWindow),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Back on another tab returns Home first; on Home it takes two presses.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: AppBottomNav(
          currentIndex: navigationShell.currentIndex,
          onTabSelected: (index) => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex),
          tabs: customerTabs,
        ),
      ),
    );
  }
}
