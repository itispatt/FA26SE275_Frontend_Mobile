import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../cart/domain/entities/cart.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../domain/entities/product.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/utils/quantity_utils.dart';
import '../../../quotes/domain/entities/quote_request.dart';

/// Entry point for the product detail route. Resolves the [Product] first —
/// [initialProduct] when the caller already has it (shop / home list, so the
/// page appears instantly), otherwise fetched by [productId] (deep link or a
/// restored app, where the router's `extra` is gone) — then hands it to
/// [_ProductDetailContent].
class CustomerProductDetailScreen extends StatefulWidget {
  const CustomerProductDetailScreen({super.key, required this.productId, this.initialProduct});

  final String productId;
  final Product? initialProduct;

  @override
  State<CustomerProductDetailScreen> createState() => _CustomerProductDetailScreenState();
}

class _CustomerProductDetailScreenState extends State<CustomerProductDetailScreen> {
  final _productService = ProductService();
  Product? _product;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    // A product from the list has no wholesale tiers: show it at once and
    // complete it behind the scenes.
    _load(silent: _product != null);
  }

  /// [silent] drops a failure: what is on screen stays usable.
  Future<void> _load({bool silent = false}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final product = await _productService.getById(widget.productId);
      if (!mounted) return;
      setState(() {
        _product = product;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = displayErrorMessage(e, fallback: 'Không thể tải sản phẩm.');
      if (_product != null && !silent) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      setState(() {
        _error = message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    if (product != null) return _ProductDetailContent(product: product, onReload: _load);

    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết sản phẩm')),
      body: _isLoading || _error == null
          ? const _ProductDetailSkeleton()
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                    const SizedBox(height: AppSpacing.md),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(label: 'Thử lại', onPressed: _load),
                  ],
                ),
              ),
            ),
    );
  }
}

/// How many of the selected unit are sold at the lower price. The reason (they
/// expire soon) is deliberately not stated here; the expiry date itself is
/// shown neutrally at the end of the page.
class _ExpiryDiscountNote extends StatelessWidget {
  const _ExpiryDiscountNote({required this.unit});

  final ProductUnit unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Giá ưu đãi', style: theme.titleSmall?.copyWith(color: AppColors.warning)),
          Text(
            'Còn ${unit.expiryDiscountQuantity} ${unit.name} giá ${formatVnd(unit.expiryDiscountPrice!)}',
            style: theme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _WholesaleTiers extends StatelessWidget {
  const _WholesaleTiers({required this.tiers, required this.baseUnitName, required this.onRequestQuote});

  final List<WholesaleTier> tiers;
  final String baseUnitName;
  final VoidCallback onRequestQuote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Giá đặt sỉ', style: theme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        for (final tier in tiers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text('Từ ${formatVnNumber(tier.minBaseQuantity)} $baseUnitName', style: theme.bodyMedium),
                ),
                Text('giảm ${formatVnNumber(tier.discountPercent)}%', style: theme.titleSmall),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        // The cart never gives these prices.
        Text(
          'Chỉ áp dụng khi gửi yêu cầu đặt sỉ. Bạn xem được giá dự kiến ngay sau khi gửi.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: 'Gửi yêu cầu đặt sỉ', variant: AppButtonVariant.outline, onPressed: onRequestQuote),
      ],
    );
  }
}

class _ProductDetailContent extends StatefulWidget {
  const _ProductDetailContent({required this.product, required this.onReload});

  final Product product;

  /// Fetches the product again and rebuilds this with it.
  final Future<void> Function() onReload;

  @override
  State<_ProductDetailContent> createState() => _ProductDetailContentState();
}

class _ProductDetailContentState extends State<_ProductDetailContent> {
  late ProductUnit? _selectedUnit;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    // Only sellable units are ever offered; `defaultUnit` prefers one that
    // can actually be bought at the current stock.
    _selectedUnit = widget.product.defaultUnit;
  }

  /// A reloaded product has new unit objects: keep the same unit and quantity
  /// as far as they still exist.
  @override
  void didUpdateWidget(_ProductDetailContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    final product = widget.product;
    if (identical(product, oldWidget.product)) return;
    _selectedUnit =
        product.units.where((u) => u.id == _selectedUnit?.id && u.isActive && u.isSale).firstOrNull ?? product.defaultUnit;
    final max = _maxQuantity;
    if (max >= 1 && _quantity > max) _quantity = max;
  }

  double get _unitPrice => _selectedUnit?.price ?? widget.product.price;

  /// How many of the selected unit can be bought (stock is in base units).
  int get _maxQuantity => widget.product.maxQuantityFor(_selectedUnit);

  /// The buy buttons are enabled only while the product is still on sale and
  /// the selected unit has stock for at least one.
  bool get _canBuy =>
      widget.product.isPurchasable && (_selectedUnit == null || widget.product.isUnitAvailable(_selectedUnit!));

  void _selectUnit(ProductUnit unit) {
    setState(() {
      _selectedUnit = unit;
      // A bigger unit has a lower cap — keep the chosen quantity within it.
      final max = widget.product.maxQuantityFor(unit);
      if (max >= 1 && _quantity > max) _quantity = max;
    });
  }

  void _addToCart() {
    final product = widget.product;
    CartScope.of(context).addProduct(product, quantity: _quantity, unit: _selectedUnit);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  /// Opens a new wholesale request with this product, unit and quantity.
  void _requestQuote() {
    final product = widget.product;
    final unit = _selectedUnit;
    if (unit == null) return;
    context.push(
      RoutePaths.customerRequestQuote,
      extra: QuoteItem(
        productUnitId: unit.id,
        quantity: _quantity,
        productId: product.id,
        productName: product.name,
        sku: product.sku,
        unitName: unit.name,
      ),
    );
  }

  Future<void> _buyNow() async {
    final product = widget.product;
    // Buy-now bypasses the shared cart entirely — it must not merge with
    // (or be affected by) whatever the user already has in their cart.
    final result = await context.push<CheckoutResult>(
      RoutePaths.customerCheckout,
      extra: CheckoutRequest(
        items: [CartItem(product: product, quantity: _quantity, unit: _selectedUnit)],
        isBuyNow: true,
      ),
    );
    if (mounted && result == CheckoutResult.pricesChanged) await widget.onReload();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final theme = Theme.of(context).textTheme;
    final total = _selectedUnit?.totalFor(_quantity) ?? _unitPrice * _quantity;
    final discounted = _selectedUnit?.discountedQuantity(_quantity) ?? 0;
    final hasDiscount = product.discountPercent > 0;
    // `_unitPrice` is already the discounted price the customer pays; the
    // strikethrough is the backend's undiscounted `sellingPrice`.
    final originalUnitPrice = hasDiscount ? _selectedUnit?.listPrice : null;
    final atMaxQuantity = _maxQuantity >= 1 && _quantity >= _maxQuantity;

    return Scaffold(
      appBar: AppBar(title: Text(product.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Stack(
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
              if (hasDiscount)
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.destructive, borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: Text(
                      '-${product.discountPercent.round()}%',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Name + brand/SKU — identity block, read first.
          Text(product.name, style: theme.headlineSmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (product.brand.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(AppRadius.sm)),
                  child: Text(product.brand, style: theme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
              if (product.sku.isNotEmpty)
                Text('SKU: ${product.sku}', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Price + promotion + stock — the decision-making block, grouped
          // together in one card so it reads as a single unit.
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(
                      formatVnd(_unitPrice),
                      style: theme.headlineSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                    ),
                    if (originalUnitPrice != null) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          formatVnd(originalUnitPrice),
                          style: theme.bodyMedium?.copyWith(
                            color: AppColors.mutedForeground,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                    ],
                    if (hasDiscount) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.destructive,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(
                            '-${product.discountPercent.round()}%',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_selectedUnit != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Đơn vị: ${_selectedUnit!.label}',
                    style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Icon(
                      _canBuy ? Icons.check_circle : Icons.cancel,
                      size: 16,
                      color: _canBuy ? AppColors.accent : AppColors.destructive,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      product.isDiscontinued
                          ? 'Ngừng kinh doanh'
                          : _canBuy
                          ? 'Còn hàng — còn $_maxQuantity ${_selectedUnit?.name ?? 'sản phẩm'}'
                          : 'Hết hàng',
                      style: theme.bodyMedium?.copyWith(
                        color: _canBuy ? AppColors.accent : AppColors.destructive,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_canBuy && _selectedUnit != null && _selectedUnit!.hasExpiryDiscount) ...[
            const SizedBox(height: AppSpacing.md),
            _ExpiryDiscountNote(unit: _selectedUnit!),
          ],

          if (product.sellableUnits.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Chọn đơn vị', style: theme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final unit in product.sellableUnits)
                  AppChip.choice(
                    label:
                        '${unit.label} — ${formatVnd(unit.price)}${product.isUnitAvailable(unit) ? '' : ' (hết hàng)'}',
                    selected: _selectedUnit?.id == unit.id,
                    // A unit the current stock can't fill stays visible but
                    // can't be picked.
                    onSelected: product.isUnitAvailable(unit) ? (_) => _selectUnit(unit) : null,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Số lượng', style: theme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _QuantityButton(
                icon: Icons.remove,
                tooltip: 'Giảm số lượng',
                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
              ),
              // 32 (not 48): each button now carries 8px of invisible tap
              // area on either side, so the visible spacing stays the same.
              SizedBox(width: 32, child: Text('$_quantity', textAlign: TextAlign.center, style: theme.titleMedium)),
              _QuantityButton(
                icon: Icons.add,
                tooltip: 'Tăng số lượng',
                onPressed: !_canBuy || atMaxQuantity ? null : () => setState(() => _quantity++),
              ),
            ],
          ),
          if (_canBuy && atMaxQuantity) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Đã đạt số lượng tồn kho tối đa.', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          ],
          if (_canBuy && discounted > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              [
                '$discounted × ${formatVnd(_selectedUnit!.expiryDiscountPrice!)}',
                if (_quantity > discounted) '${_quantity - discounted} × ${formatVnd(_unitPrice)}',
              ].join(' + '),
              style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
            ),
          ],
          if (product.wholesaleTiers.isNotEmpty && !product.isDiscontinued && _selectedUnit != null) ...[
            const Divider(height: AppSpacing.xl),
            _WholesaleTiers(
              tiers: product.wholesaleTiers,
              baseUnitName: product.baseUnitName,
              onRequestQuote: _requestQuote,
            ),
          ],
          const Divider(height: AppSpacing.xl),
          if (product.description.isNotEmpty) ...[
            Text('Mô tả', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(product.description, style: theme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
          ],
          if (product.storageGuide != null && product.storageGuide!.isNotEmpty) ...[
            Text('Hướng dẫn bảo quản', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(product.storageGuide!, style: theme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
          ],
          if (product.nearestExpiryDate case final date?) ...[
            Text('Hạn sử dụng gần nhất', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
              style: theme.bodyMedium,
            ),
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
                    formatVnd(total),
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
                      onPressed: _canBuy ? _addToCart : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Mua ngay',
                      icon: const Icon(Icons.flash_on, size: 18),
                      onPressed: _canBuy ? _buyNow : null,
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
  const _QuantityButton({required this.icon, required this.tooltip, this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // 32px circle drawn inside a 48x48 tap target (Material minimum).
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: 24,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
                child: Icon(icon, size: 16, color: onPressed == null ? AppColors.mutedForeground : AppColors.foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder while a product is fetched by id (deep link / restored app):
/// square image, name, brand + SKU, price card, unit chips, quantity — same
/// padding and order as [_ProductDetailContent].
class _ProductDetailSkeleton extends StatelessWidget {
  const _ProductDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải sản phẩm',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: const [
          AspectRatio(aspectRatio: 1, child: AppSkeleton(borderRadius: 12)),
          SizedBox(height: AppSpacing.md),
          LinesSkeleton(lines: 2, lineHeight: 20),
          SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AppSkeleton(width: 72, height: 20, borderRadius: AppRadius.sm),
              SizedBox(width: AppSpacing.sm),
              AppSkeleton(width: 96, height: 12, borderRadius: 6),
            ],
          ),
          SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 140, height: 24, borderRadius: 12),
                SizedBox(height: AppSpacing.sm),
                AppSkeleton(width: 100, height: 12, borderRadius: 6),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.lg),
          AppSkeleton(width: 96, height: 14, borderRadius: 7),
          SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AppSkeleton(width: 88, height: 32, borderRadius: AppRadius.sm),
              SizedBox(width: AppSpacing.sm),
              AppSkeleton(width: 88, height: 32, borderRadius: AppRadius.sm),
            ],
          ),
        ],
      ),
    );
  }
}
