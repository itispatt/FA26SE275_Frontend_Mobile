import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../domain/entities/product.dart';

class CustomerProductDetailScreen extends StatefulWidget {
  const CustomerProductDetailScreen({super.key, required this.product});

  final Product product;

  @override
  State<CustomerProductDetailScreen> createState() => _CustomerProductDetailScreenState();
}

class _CustomerProductDetailScreenState extends State<CustomerProductDetailScreen> {
  late ProductUnit? _selectedUnit;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    final units = widget.product.units;
    _selectedUnit = units.isEmpty ? null : units.firstWhere((u) => u.isDefault, orElse: () => units.first);
  }

  double get _unitPrice => _selectedUnit?.price ?? widget.product.price;

  void _addToCart() {
    final product = widget.product;
    CartScope.of(context).addProduct(product, quantity: _quantity, unit: _selectedUnit);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final theme = Theme.of(context).textTheme;
    final total = _unitPrice * _quantity;

    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 1,
              child: product.imageUrl == null
                  ? const _ProductImagePlaceholder()
                  : Image.network(
                      product.imageUrl!,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) =>
                          progress == null ? child : const _ProductImagePlaceholder(),
                      errorBuilder: (context, error, stackTrace) => const _ProductImagePlaceholder(),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(product.name, style: theme.headlineSmall),
          if (product.brand.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(product.brand, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text('${_unitPrice.toStringAsFixed(0)}₫', style: theme.titleLarge?.copyWith(color: AppColors.primary)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            product.inStock ? 'Còn hàng (còn ${product.stock})' : 'Hết hàng',
            style: theme.bodyMedium?.copyWith(color: product.inStock ? AppColors.accent : AppColors.destructive),
          ),
          if (product.units.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Chọn đơn vị', style: theme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final unit in product.units)
                  ChoiceChip(
                    label: Text('${unit.name} — ${unit.price.toStringAsFixed(0)}₫'),
                    selected: _selectedUnit?.id == unit.id,
                    onSelected: (_) => setState(() => _selectedUnit = unit),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text('Số lượng', style: theme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _QuantityButton(icon: Icons.remove, onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null),
              SizedBox(width: 48, child: Text('$_quantity', textAlign: TextAlign.center, style: theme.titleMedium)),
              _QuantityButton(
                icon: Icons.add,
                onPressed: product.stock > 0 && _quantity >= product.stock ? null : () => setState(() => _quantity++),
              ),
            ],
          ),
          if (product.stock > 0 && _quantity >= product.stock) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Đã đạt số lượng tồn kho tối đa.', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          ],
          const Divider(height: AppSpacing.lg),
          if (product.description.isNotEmpty) ...[
            Text('Mô tả', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(product.description, style: theme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
          ],
          if (product.storageGuide != null) ...[
            Text('Hướng dẫn bảo quản', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(product.storageGuide!, style: theme.bodyMedium),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.base),
          decoration: BoxDecoration(color: AppColors.card, border: Border(top: BorderSide(color: AppColors.border))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text('Tổng cộng:', style: theme.bodyMedium),
                  const Spacer(),
                  Text(
                    '${total.toStringAsFixed(0)}₫',
                    style: theme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Thêm vào giỏ hàng',
                      variant: AppButtonVariant.outline,
                      icon: const Icon(Icons.add_shopping_cart_outlined, size: 18),
                      onPressed: product.inStock ? _addToCart : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Mua ngay',
                      icon: const Icon(Icons.flash_on, size: 18),
                      onPressed: product.inStock
                          ? () {
                              _addToCart();
                              context.go(RoutePaths.customerCheckout);
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.shopping_bag_outlined, size: 40, color: AppColors.mutedForeground),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({required this.icon, this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
        child: Icon(icon, size: 16, color: onPressed == null ? AppColors.mutedForeground : AppColors.foreground),
      ),
    );
  }
}
