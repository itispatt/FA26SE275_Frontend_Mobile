import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/routing/route_paths.dart';

/// Shortcut to Saved Recipes, shown in the recipes tab's [AppBar]. [onReturn],
/// if given, runs after the Saved Recipes screen is popped — for a screen
/// with its own already-loaded recipe list to re-sync bookmark flags that may
/// have changed there (see [RecipeService.refreshBookmarkedIds]).
class BookmarkIconButton extends StatelessWidget {
  const BookmarkIconButton({super.key, this.onReturn});

  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Công thức đã lưu',
      onPressed: () async {
        await context.push(RoutePaths.customerBookmarks);
        onReturn?.call();
      },
      icon: const Icon(Icons.bookmark_border),
    );
  }
}
