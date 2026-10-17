import 'package:flutter/material.dart';
import '../../features/products/domain/entities/product.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'app_card.dart';

class _ProductCardPlaceholder extends StatelessWidget {
  const _ProductCardPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.shopping_bag_outlined, size: 28, color: AppColors.mutedForeground),
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onTap, this.onAddToCart});

  final Product product;
  final VoidCallback? onTap;
  final VoidCallback? onAddToCart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: product.imageUrl == null
                  ? const _ProductCardPlaceholder()
                  : Image.network(
                      product.imageUrl!,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) => progress == null ? child : const _ProductCardPlaceholder(),
                      errorBuilder: (context, error, stackTrace) => const _ProductCardPlaceholder(),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(product.name, style: theme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  '${product.price.toStringAsFixed(0)}₫',
                  style: theme.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.inStock ? 'In stock' : 'Out of stock',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodySmall?.copyWith(color: product.inStock ? AppColors.accent : AppColors.destructive),
                      ),
                    ),
                    InkWell(
                      onTap: product.inStock ? onAddToCart : null,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.add_shopping_cart_outlined,
                          size: 18,
                          color: product.inStock ? AppColors.primary : AppColors.mutedForeground,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
