import 'package:flutter/material.dart';
import '../../../core/cart/cart_scope.dart';
import '../../../core/models/product.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';

class CustomerProductDetailScreen extends StatelessWidget {
  const CustomerProductDetailScreen({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.shopping_bag_outlined, size: 40, color: AppColors.mutedForeground),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(product.name, style: theme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text('${product.price.toStringAsFixed(0)}₫', style: theme.titleLarge?.copyWith(color: AppColors.primary)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            product.inStock ? 'In stock (${product.stock} left)' : 'Out of stock',
            style: theme.bodyMedium?.copyWith(color: product.inStock ? AppColors.accent : AppColors.destructive),
          ),
          const SizedBox(height: AppSpacing.md),
          if (product.description.isNotEmpty) Text(product.description, style: theme.bodyMedium),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Add to cart',
            icon: const Icon(Icons.add_shopping_cart_outlined, size: 18),
            onPressed: product.inStock
                ? () {
                    CartScope.of(context).addProduct(product);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${product.name} added to cart')),
                    );
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
