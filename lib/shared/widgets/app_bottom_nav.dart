import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/locale_controller.dart';
import '../../core/theme/app_colors.dart';

/// One tab of [AppBottomNav]; [labelKey] is an i18n key (see `app_strings.dart`).
class AppNavTab {
  const AppNavTab({required this.icon, required this.selectedIcon, required this.labelKey});

  final IconData icon;
  final IconData selectedIcon;
  final String labelKey;
}

/// Bottom navigation shared by every role shell. [tabs] holds the 4 standard
/// destinations (2 left, 2 right); the AI Scan action sits in the notch
/// between them as an elevated circular button rather than a normal
/// [AppNavTab]. It's still shell branch index [_aiScanIndex] (not a pushed
/// route) so the bar stays mounted while that branch is active.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.navigationShell, required this.tabs});

  final StatefulNavigationShell navigationShell;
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
              selected: navigationShell.currentIndex == _aiScanIndex,
              onTap: () => navigationShell.goBranch(
                _aiScanIndex,
                initialLocation: navigationShell.currentIndex == _aiScanIndex,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(BuildContext context, AppNavTab tab, int index) {
    final selected = navigationShell.currentIndex == index;
    final color = selected ? AppColors.primary : AppColors.mutedForeground;
    return Expanded(
      child: InkWell(
        onTap: () => navigationShell.goBranch(index, initialLocation: index == navigationShell.currentIndex),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? tab.selectedIcon : tab.icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(
              context.tr(tab.labelKey),
              style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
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
              color: selected ? AppColors.accent : AppColors.primary,
              border: Border.all(color: AppColors.background, width: 3),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: const Icon(Icons.add_a_photo_outlined, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 2),
          Text(
            'Quét AI',
            style: TextStyle(
              fontSize: 11,
              color: selected ? AppColors.accent : AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
