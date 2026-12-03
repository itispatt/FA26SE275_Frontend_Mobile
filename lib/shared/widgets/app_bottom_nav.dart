import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/realtime/notification_center.dart';
import 'notification_badge.dart';

/// One tab of [AppBottomNav].
class AppNavTab {
  const AppNavTab({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.showsUnreadNotifications = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Puts a dot on the icon while there are unread notifications
  /// ([NotificationCenter]) — no number; the count is on the home bell.
  final bool showsUnreadNotifications;
}

/// Bottom navigation shared by every role shell — and reused as-is by any
/// screen pushed *outside* the shell (e.g. cart) that still wants the same
/// bar. [tabs] holds the 4 standard destinations (2 left, 2 right); the AI
/// Scan action sits in the notch between them as an elevated circular
/// button rather than a normal [AppNavTab]. Driven by [currentIndex] +
/// [onTabSelected] (index 0/1 left tabs, 2 = AI Scan, 3/4 right tabs)
/// rather than a `StatefulNavigationShell` directly, so a caller outside
/// the shell can still render the identical bar and decide for itself how
/// a tap should navigate (e.g. `context.go` back into the shell branch).
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex, required this.onTabSelected, required this.tabs});

  /// Index of the currently-highlighted destination, or any value outside
  /// `0..4` (e.g. `-1`) to highlight none — used when this screen isn't
  /// itself one of the 5 destinations.
  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final List<AppNavTab> tabs;

  static const _barHeight = 64.0;
  static const _buttonSize = 52.0;
  static const _aiScanIndex = 2;

  @override
  Widget build(BuildContext context) {
    assert(tabs.length == 4, 'AppBottomNav expects exactly 4 standard tabs around the AI Scan button');
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return SizedBox(
      height: _barHeight + _buttonSize / 2 + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: _barHeight + bottomInset,
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: const BoxDecoration(
                color: AppColors.sidebar,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  _navItem(context, tabs[0], 0),
                  _navItem(context, tabs[1], 1),
                  const SizedBox(width: _buttonSize),
                  _navItem(context, tabs[2], 3),
                  _navItem(context, tabs[3], 4),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: _AiScanButton(
              selected: currentIndex == _aiScanIndex,
              onTap: () => onTabSelected(_aiScanIndex),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(BuildContext context, AppNavTab tab, int index) {
    final selected = currentIndex == index;
    final color = selected ? AppColors.primary : AppColors.mutedForeground;
    return Expanded(
      child: InkWell(
        onTap: () => onTabSelected(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (tab.showsUnreadNotifications)
              ListenableBuilder(
                listenable: NotificationCenter.instance,
                builder: (context, child) =>
                    NotificationDot(visible: NotificationCenter.instance.unreadCount > 0, child: child!),
                child: Icon(selected ? tab.selectedIcon : tab.icon, color: color, size: 24),
              )
            else
              Icon(selected ? tab.selectedIcon : tab.icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(
              tab.label,
              style: TextStyle(fontSize: AppTypography.xs, color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiScanButton extends StatelessWidget {
  const _AiScanButton({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppBottomNav._buttonSize,
            height: AppBottomNav._buttonSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
              border: Border.all(color: selected ? AppColors.primaryContainer : AppColors.background, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primaryForeground, size: 26),
          ),
          const SizedBox(height: 2),
          Text(
            'Quét AI',
            style: TextStyle(
              fontSize: AppTypography.xs,
              color: selected ? AppColors.primary : AppColors.mutedForeground,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
