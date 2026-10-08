import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/language_switcher.dart';
import '../../../shared/widgets/recipe_card.dart';

class CustomerProfileScreen extends StatelessWidget {
  const CustomerProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);
    final user = session.user;
    final theme = Theme.of(context).textTheme;
    final bookmarked = mockRecipes.where((r) => mockBookmarkedRecipeIds.contains(r.id)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Center(
            child: CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.muted,
              child: Text(
                (user?.name.isNotEmpty ?? false) ? user!.name.substring(0, 1).toUpperCase() : '?',
                style: theme.headlineSmall?.copyWith(color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(user?.name ?? '', style: theme.titleLarge, textAlign: TextAlign.center),
          Text(user?.email ?? '', style: theme.bodySmall, textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: const Text('My orders'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RoutePaths.customerOrderHistory),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.bookmark_border),
                  title: const Text('Bookmarked recipes'),
                  trailing: Text('${bookmarked.length}'),
                  onTap: () => _showBookmarks(context, bookmarked),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  trailing: const LanguageSwitcher(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: context.tr('profile.logout'),
            variant: AppButtonVariant.outline,
            onPressed: () {
              session.signOut();
              context.go(RoutePaths.guestHome);
            },
          ),
        ],
      ),
    );
  }

  void _showBookmarks(BuildContext context, List bookmarked) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        expand: false,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            Text('Bookmarked recipes', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            for (final recipe in bookmarked)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(
                  recipe: recipe,
                  isBookmarked: true,
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push(RoutePaths.customerRecipeDetail, extra: recipe);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
