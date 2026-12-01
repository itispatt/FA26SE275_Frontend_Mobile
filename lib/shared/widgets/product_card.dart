import 'package:flutter/material.dart';
import '../../features/products/domain/entities/product.dart';
import '../../features/cart/presentation/cart_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_utils.dart';

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(child: Icon(Icons.shopping_bag_outlined, size: 28, color: AppColors.mutedForeground));
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color, this.textColor = Colors.white});

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Text(text, style: TextStyle(fontSize: AppTypography.xs, fontWeight: FontWeight.w600, color: textColor, height: 1)),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.size,
    this.onTap,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Material(
      color: disabled ? backgroundColor.withValues(alpha: 0.4) : backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: size, height: size, child: Icon(icon, size: size * 0.6, color: iconColor)),
      ),
    );
  }
}

/// Add-to-cart control for a [ProductCard]: a lone "+" button when the
/// product isn't in the cart yet, or an inline `[ − ] qty [ + ]` stepper once
/// it is. Driven entirely by [quantity] (read from [CartController] by the
/// parent) rather than owning local state, so it always reflects the cart's
/// actual truth — e.g. a line removed from the cart screen is reflected here
/// too, without the two falling out of sync.
class _AddToCartControl extends StatelessWidget {
  const _AddToCartControl({required this.quantity, required this.maxQuantity, required this.onChanged});

  final int quantity;
  final int maxQuantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    if (quantity <= 0) {
      return _CircleIconButton(
        icon: Icons.add,
        backgroundColor: AppColors.primary,
        iconColor: AppColors.primaryForeground,
        size: 28,
        onTap: maxQuantity > 0 ? () => onChanged(1) : null,
      );
    }
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CircleIconButton(
            icon: Icons.remove,
            backgroundColor: AppColors.primary,
            iconColor: AppColors.primaryForeground,
            size: 24,
            onTap: () => onChanged(quantity - 1),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppTypography.sm, fontWeight: FontWeight.w500),
            ),
          ),
          _CircleIconButton(
            icon: Icons.add,
            backgroundColor: AppColors.primary,
            iconColor: AppColors.primaryForeground,
            size: 24,
            onTap: quantity < maxQuantity ? () => onChanged(quantity + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// Product grid tile for the Shop tab: image with discount/low-stock badges,
/// brand/name/unit/stock, price (with strikethrough original when
/// discounted), and an add-to-cart control. The whole body navigates to the
/// product detail on tap; only the stepper's own "−"/"+" buttons intercept
/// the tap when the product is already in the cart (nested `InkWell`s win
/// the gesture arena over the outer one, so this needs no extra guarding).
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onTap});

  final Product product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final unit = product.defaultUnit;
    final cartController = CartScope.of(context);

    var cartQuantity = 0;
    for (final item in cartController.cart.items) {
      if (item.product.id == product.id && item.unit?.id == unit?.id) {
        cartQuantity = item.quantity;
        break;
      }
    }

    final hasDiscount = product.discountPercent > 0;
    // Out of stock covers every reason the backend won't sell it (sold out,
    // discontinued, no unit buyable at the current stock) — the card has no
    // room to tell them apart, and none of them can be added to the cart.
    final isOutOfStock = !product.isPurchasable;
    final isLowStock = !isOutOfStock && product.stock <= product.minStock;
    // How many of the *displayed* unit are left (stock is in base units).
    final unitStock = product.maxQuantityFor(unit);
    // `price` is what the customer is charged (discount applied); the
    // strikethrough is the backend's undiscounted `sellingPrice`.
    final salePrice = unit?.price ?? product.price;
    final originalPrice = hasDiscount && unit?.listPrice != null ? unit!.listPrice!.round() : null;
    final weightLabel = unit?.weightLabel;
    final unitLabel = unit == null
        ? ''
        : weightLabel == null
        ? unit.name
        : '${unit.name} · $weightLabel';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border, width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Container(
                        color: AppColors.muted,
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: product.imageUrl == null
                            ? const _ProductImagePlaceholder()
                            : Image.network(
                                product.imageUrl!,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, progress) =>
                                    progress == null ? child : const _ProductImagePlaceholder(),
                                errorBuilder: (context, error, stackTrace) => const _ProductImagePlaceholder(),
                              ),
                      ),
                    ),
                    if (hasDiscount)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: _Badge(text: '-${product.discountPercent.round()}%', color: AppColors.destructive),
                      ),
                    if (isOutOfStock)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: _Badge(text: 'Hết hàng', color: AppColors.destructive),
                      )
                    else if (isLowStock)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: _Badge(
                          text: 'Sắp hết',
                          color: AppColors.secondary,
                          textColor: AppColors.secondaryForeground,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Reserve the brand line's height even when there is no
                    // brand, so cards with and without a brand still line up
                    // the rest of their content (name/price/add-to-cart row)
                    // at the same vertical position in the grid.
                    SizedBox(
                      height: AppTypography.xs * 1.2,
                      child: product.brand.isEmpty
                          ? null
                          : Text(
                              product.brand,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodySmall?.copyWith(fontSize: AppTypography.xs, color: AppColors.mutedForeground),
                            ),
                    ),
                    const SizedBox(height: 2),
                    // Fixed height for 2 lines regardless of actual line
                    // count, so a 1-line name doesn't leave the rest of the
                    // card (unit/stock/price row) sitting higher than on a
                    // card with a 2-line name — keeps every cell in the grid
                    // visually aligned instead of looking uneven.
                    SizedBox(
                      height: AppTypography.sm * 1.2 * 2,
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodyMedium?.copyWith(fontSize: AppTypography.sm, fontWeight: FontWeight.w500, height: 1.2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            unitLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.bodySmall?.copyWith(fontSize: AppTypography.xs, color: AppColors.mutedForeground),
                          ),
                        ),
                        Text(
                          isOutOfStock ? 'Hết hàng' : 'Còn $unitStock',
                          style: theme.bodySmall?.copyWith(
                            fontSize: AppTypography.xs,
                            fontWeight: isOutOfStock || isLowStock ? FontWeight.w600 : FontWeight.normal,
                            color: isOutOfStock
                                ? AppColors.destructive
                                : isLowStock
                                ? AppColors.secondary
                                : AppColors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (originalPrice != null)
                                Text(
                                  formatVnd(originalPrice),
                                  style: theme.bodySmall?.copyWith(
                                    fontSize: AppTypography.xs,
                                    color: AppColors.mutedForeground,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                              Text(
                                formatVnd(salePrice),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodyMedium?.copyWith(
                                  fontSize: AppTypography.sm,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _AddToCartControl(
                          quantity: cartQuantity,
                          maxQuantity: isOutOfStock ? 0 : unitStock,
                          onChanged: (quantity) {
                            if (quantity <= 0) {
                              cartController.removeProduct(product.id, unit: unit);
                            } else if (cartQuantity == 0) {
                              cartController.addProduct(product, quantity: quantity, unit: unit);
                            } else {
                              cartController.updateQuantity(product.id, quantity, unit: unit);
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
