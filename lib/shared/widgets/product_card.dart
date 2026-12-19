import 'package:flutter/material.dart';
import '../../features/products/domain/entities/product.dart';
import '../../features/cart/presentation/cart_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_utils.dart';
import 'app_button.dart';
import 'skeleton.dart';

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

/// Circular icon button drawn at [size] but always hit-testable over a
/// [kMinInteractiveDimension] (48dp) square — the visual stays compact while
/// the touch target meets the Material minimum.
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.size,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Semantics(
      button: true,
      enabled: !disabled,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: kMinInteractiveDimension / 2,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: disabled ? backgroundColor.withValues(alpha: 0.4) : backgroundColor,
                ),
                child: Icon(icon, size: size * 0.6, color: iconColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Add-to-cart row for a [ProductCard], always [kMinInteractiveDimension]
/// tall so every card in the grid lines up: a full-width "Thêm vào giỏ"
/// button when the product isn't in the cart yet, or a full-width
/// `[ − ]  qty  [ + ]` stepper once it is. Driven entirely by [quantity]
/// (read from [CartController] by the parent) rather than owning local
/// state, so it always reflects the cart's actual truth — e.g. a line removed
/// from the cart screen is reflected here too, without the two falling out
/// of sync.
class _AddToCartControl extends StatelessWidget {
  const _AddToCartControl({required this.quantity, required this.maxQuantity, required this.onChanged});

  final int quantity;
  final int maxQuantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    if (quantity <= 0) {
      final available = maxQuantity > 0;
      return SizedBox(
        height: kMinInteractiveDimension,
        width: double.infinity,
        child: Center(
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              label: available ? 'Thêm vào giỏ' : 'Hết hàng',
              size: AppButtonSize.sm,
              icon: available ? const Icon(Icons.add_shopping_cart, size: 16) : null,
              onPressed: available ? () => onChanged(1) : null,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: kMinInteractiveDimension,
      child: Row(
        children: [
          _CircleIconButton(
            icon: Icons.remove,
            backgroundColor: AppColors.primary,
            iconColor: AppColors.primaryForeground,
            size: 32,
            tooltip: 'Giảm số lượng',
            onTap: () => onChanged(quantity - 1),
          ),
          Expanded(
            child: Container(
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                semanticsLabel: 'Số lượng trong giỏ: $quantity',
                style: const TextStyle(fontSize: AppTypography.sm, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          _CircleIconButton(
            icon: Icons.add,
            backgroundColor: AppColors.primary,
            iconColor: AppColors.primaryForeground,
            size: 32,
            tooltip: 'Tăng số lượng',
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

  // Layout constants of the text block under the image — shared by [build]
  // and [contentHeight] so the grid cell is always exactly as tall as the
  // card, at any screen width and any system text size.
  static const double _padH = 10;
  static const double _padTop = AppSpacing.sm;
  static const double _padBottom = 10;
  static const double _gapBrandName = 2;
  static const double _gapNameUnit = AppSpacing.xs;
  static const double _gapUnitPrice = 6;
  static const double _gapPriceControl = AppSpacing.xs;
  static const double _border = 0.5;
  static const double _tightLine = 1.2;
  static const double _bodyLine = 1.4;

  static double _line(TextScaler scaler, double fontSize, double lineHeight) => scaler.scale(fontSize) * lineHeight;

  /// Height of everything below the square image, for the given text scale.
  /// The grid sizes each cell as `cardWidth + contentHeight(scaler)`.
  static double contentHeight(TextScaler scaler) =>
      _border * 2 +
      _padTop +
      _line(scaler, AppTypography.xs, _tightLine) + // brand
      _gapBrandName +
      _line(scaler, AppTypography.sm, _tightLine) * 2 + // name (2 lines)
      _gapNameUnit +
      _line(scaler, AppTypography.xs, _bodyLine) + // unit · stock
      _gapUnitPrice +
      _line(scaler, AppTypography.xs, _bodyLine) + // strikethrough price
      _line(scaler, AppTypography.sm, _bodyLine) + // sale price
      _gapPriceControl +
      kMinInteractiveDimension + // add-to-cart row
      _padBottom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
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
            border: Border.all(color: AppColors.border, width: _border),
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
                    if (!isOutOfStock && unit != null && unit.hasExpiryDiscount)
                      Positioned(
                        left: 6,
                        right: 6,
                        bottom: 6,
                        // Shrinks rather than overflows at large text sizes.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: _Badge(
                            text: 'Cận hạn ${formatVnd(unit.expiryDiscountPrice!)}',
                            color: AppColors.warning,
                          ),
                        ),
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
                padding: const EdgeInsets.fromLTRB(_padH, _padTop, _padH, _padBottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Every line below sits in a box of fixed (text-scaled)
                    // height, so all cards line up in the grid and
                    // [contentHeight] can size the grid cell exactly.
                    // The brand line is reserved even when there is no brand.
                    SizedBox(
                      height: _line(scaler, AppTypography.xs, _tightLine),
                      child: product.brand.isEmpty
                          ? null
                          : Text(
                              product.brand,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodySmall?.copyWith(
                                fontSize: AppTypography.xs,
                                color: AppColors.mutedForeground,
                                height: _tightLine,
                              ),
                            ),
                    ),
                    const SizedBox(height: _gapBrandName),
                    // Fixed height for 2 lines regardless of actual line
                    // count, so a 1-line name doesn't leave the rest of the
                    // card sitting higher than on a card with a 2-line name.
                    SizedBox(
                      height: _line(scaler, AppTypography.sm, _tightLine) * 2,
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodyMedium?.copyWith(
                          fontSize: AppTypography.sm,
                          fontWeight: FontWeight.w500,
                          height: _tightLine,
                        ),
                      ),
                    ),
                    const SizedBox(height: _gapNameUnit),
                    SizedBox(
                      height: _line(scaler, AppTypography.xs, _bodyLine),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              unitLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodySmall?.copyWith(
                                fontSize: AppTypography.xs,
                                color: AppColors.mutedForeground,
                                height: _bodyLine,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              isOutOfStock ? 'Hết hàng' : 'Còn $unitStock',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.bodySmall?.copyWith(
                                fontSize: AppTypography.xs,
                                height: _bodyLine,
                                fontWeight: isOutOfStock || isLowStock ? FontWeight.w600 : FontWeight.normal,
                                color: isOutOfStock
                                    ? AppColors.destructive
                                    : isLowStock
                                    ? AppColors.secondary
                                    : AppColors.mutedForeground,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: _gapUnitPrice),
                    // Strikethrough line is reserved even without a discount
                    // so prices and the add-to-cart row line up across cards.
                    SizedBox(
                      height: _line(scaler, AppTypography.xs, _bodyLine),
                      child: originalPrice == null
                          ? null
                          : Text(
                              formatVnd(originalPrice),
                              maxLines: 1,
                              style: theme.bodySmall?.copyWith(
                                fontSize: AppTypography.xs,
                                height: _bodyLine,
                                color: AppColors.mutedForeground,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                    ),
                    SizedBox(
                      height: _line(scaler, AppTypography.sm, _bodyLine),
                      child: Text(
                        formatVnd(salePrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.bodyMedium?.copyWith(
                          fontSize: AppTypography.sm,
                          height: _bodyLine,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: _gapPriceControl),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading placeholder for one [ProductCard] cell in the Shop grid. Built from
/// the card's own layout constants, so it is exactly as tall as a real card
/// (`cardWidth + ProductCard.contentHeight(scaler)`) at any text size and the
/// grid doesn't jump when products arrive.
class ShopProductCardSkeleton extends StatelessWidget {
  const ShopProductCardSkeleton({super.key});

  /// A bar about the cap height of [fontSize], vertically centred in a box
  /// as tall as the real text line.
  static Widget _line(TextScaler scaler, double fontSize, double lineHeight, double widthFactor) {
    final barHeight = scaler.scale(fontSize) * 0.8;
    return SizedBox(
      height: ProductCard._line(scaler, fontSize, lineHeight),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: widthFactor,
          child: AppSkeleton(height: barHeight, borderRadius: barHeight / 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    const xs = AppTypography.xs;
    const sm = AppTypography.sm;
    const tight = ProductCard._tightLine;
    const body = ProductCard._bodyLine;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border, width: ProductCard._border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AspectRatio(aspectRatio: 1, child: AppSkeleton(borderRadius: 0)),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ProductCard._padH,
              ProductCard._padTop,
              ProductCard._padH,
              ProductCard._padBottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _line(scaler, xs, tight, 0.4), // brand
                const SizedBox(height: ProductCard._gapBrandName),
                _line(scaler, sm, tight, 0.95), // name, line 1
                _line(scaler, sm, tight, 0.6), // name, line 2
                const SizedBox(height: ProductCard._gapNameUnit),
                // unit · stock
                SizedBox(
                  height: ProductCard._line(scaler, xs, body),
                  child: Row(
                    children: [
                      Expanded(child: _line(scaler, xs, body, 0.6)),
                      AppSkeleton(width: 40, height: scaler.scale(xs) * 0.8, borderRadius: 6),
                    ],
                  ),
                ),
                const SizedBox(height: ProductCard._gapUnitPrice),
                // Strikethrough-price line stays empty, as on most real cards.
                SizedBox(height: ProductCard._line(scaler, xs, body)),
                _line(scaler, sm, body, 0.45), // sale price
                const SizedBox(height: ProductCard._gapPriceControl),
                // "Thêm vào giỏ" button row.
                const SizedBox(
                  height: kMinInteractiveDimension,
                  child: Center(child: AppSkeleton(height: 36, borderRadius: AppRadius.md)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
