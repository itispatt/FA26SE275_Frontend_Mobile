import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/routing/route_paths.dart';

/// Shortcut to Saved Recipes, shown alongside [CartIconButton] in every
/// customer tab's [AppBar].
class BookmarkIconButton extends StatelessWidget {
  const BookmarkIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Công thức đã lưu',
      onPressed: () => context.push(RoutePaths.customerBookmarks),
      icon: const Icon(Icons.bookmark_border),
    );
  }
}
