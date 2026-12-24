import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// A product's photo, with the same placeholder (bag icon on the muted surface) while it loads, when it
/// fails and when the product has none. Size it from outside (AspectRatio, SizedBox...).
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.url, this.fit = BoxFit.cover, this.iconSize = 28});

  final String? url;
  final BoxFit fit;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.muted,
      child: Center(child: Icon(Icons.shopping_bag_outlined, size: iconSize, color: AppColors.mutedForeground)),
    );
    final src = url;
    if (src == null || src.isEmpty) return placeholder;
    return Image.network(
      src,
      fit: fit,
      loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
  }
}
