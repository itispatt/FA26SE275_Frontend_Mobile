import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../customer/customer_shell.dart';
import '../../domain/entities/cart.dart';
import '../cart_scope.dart';

/// Maps an [AppBottomNav] tap (index 0/1 = Home/Recipes, 2 = AI Scan, 3/4 =
/// Shop/Profile — same scheme as the shell's branch order) back into the
/// shell, since cart is pushed outside it and has no `StatefulNavigationShell`
/// of its own to call `goBranch` on.
void _goToShellTab(BuildContext context, int index) {
  switch (index) {
    case 0:
      context.go(RoutePaths.customerHome);
    case 1:
      context.go(RoutePaths.customerRecipes);
    case 2:
      context.go(RoutePaths.customerAiCamera);
    case 3:
      context.go(RoutePaths.customerShop);
    case 4:
      context.go(RoutePaths.customerProfile);
  }
}

class CustomerCartScreen extends StatefulWidget {
  const CustomerCartScreen({super.key});

  @override
  State<CustomerCartScreen> createState() => _CustomerCartScreenState();
}

class _CustomerCartScreenState extends State<CustomerCartScreen> {
  /// Ticked lines, keyed by `productId_unitId` — nothing is selected by
  /// default, mirroring the reference UI (order total starts at 0 until
  /// the customer picks what to buy).
  final Set<String> _selectedKeys = {};

  String _keyOf(CartItem item) => '${item.product.id}_${item.unit?.id}';

  @override
  void initState() {
    super.initState();
    // The cart may have changed on another device since it was last read.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.getInheritedWidgetOfExactType<CartScope>()?.notifier?.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = CartScope.of(context);
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final count = controller.cart.items.length;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(child: Text('Giỏ hàng', overflow: TextOverflow.ellipsis)),
                if (count > 0) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Badge(
                    label: Text('$count'),
                    backgroundColor: AppColors.primary,
                    textColor: AppColors.primaryForeground,
                  ),
                ],
              ],
            );
          },
        ),
        actions: [
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Xóa giỏ hàng',
              onPressed: controller.cart.items.isEmpty
                  ? null
                  : () async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Xóa giỏ hàng?'),
                          content: const Text('Hành động này sẽ xóa toàn bộ sản phẩm trong giỏ hàng của bạn.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Hủy')),
                            TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Xóa')),
                          ],
                        ),
                      );
                      if (confirmed ?? false) controller.clear();
                    },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: 'Lịch sử đơn hàng',
            onPressed: () => context.push(RoutePaths.customerOrderHistory),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final cart = controller.cart;
          if (cart.items.isEmpty && controller.isLoading) return const _CartSkeleton();
          if (cart.items.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.shopping_cart_outlined, size: 40, color: AppColors.mutedForeground),
                  const SizedBox(height: AppSpacing.md),
                  Text('Giỏ hàng của bạn đang trống.', style: theme.bodyMedium),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(label: 'Mua sắm ngay', onPressed: () => context.go(RoutePaths.customerShop)),
                ],
              ),
            );
          }

          // Drop selections for lines that left the cart or can no longer be
          // ordered, so a stale key never lingers.
          final validKeys = cart.items.where((item) => item.purchasable).map(_keyOf).toSet();
          _selectedKeys.retainWhere(validKeys.contains);
          final selectedItems = cart.items.where((item) => _selectedKeys.contains(_keyOf(item))).toList();
          final allSelected = validKeys.isNotEmpty && _selectedKeys.length == validKeys.length;
          final subtotal = selectedItems.fold<double>(0, (sum, item) => sum + item.subtotal);

          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.only(right: AppSpacing.base),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    final key = _keyOf(item);
                    final selected = _selectedKeys.contains(key);
                    final available = item.availableQuantity;
                    // A guest line has no server stock figure: use the product's.
                    final limit = available ?? item.product.cartLimitFor(item.unit);
                    // Ordering more than is left, though some still is.
                    final overStock =
                        !item.purchasable && available != null && available >= 1 && item.quantity > available;
                    return Dismissible(
                      key: ValueKey(key),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) {
                        _selectedKeys.remove(key);
                        controller.removeProduct(item.product.id, unit: item.unit);
                      },
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                        color: AppColors.destructive,
                        child: const Icon(Icons.delete_outline, color: AppColors.destructiveForeground),
                      ),
                      child: _CartItemRow(
                        item: item,
                        selected: selected,
                        onSelectedChanged: (value) => setState(() {
                          if (value) {
                            _selectedKeys.add(key);
                          } else {
                            _selectedKeys.remove(key);
                          }
                        }),
                        // Stops at 1; removing is the trash button's job.
                        onDecrease: item.quantity <= 1 || !item.purchasable
                            ? null
                            : () => controller.updateQuantity(item.product.id, item.quantity - 1, unit: item.unit),
                        onReduceToAvailable: overStock
                            ? () => controller.updateQuantity(item.product.id, available, unit: item.unit)
                            : null,
                        onRemove: () {
                          _selectedKeys.remove(key);
                          controller.removeProduct(item.product.id, unit: item.unit);
                        },
                        onIncrease: !item.purchasable || (limit != null && item.quantity >= limit)
                            ? null
                            : () => controller.updateQuantity(item.product.id, item.quantity + 1, unit: item.unit),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          // Checkbox + label share one 48dp-tall tap target and
                          // read as a single "Tất cả" checkbox to screen readers.
                          MergeSemantics(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              onTap: () => setState(() {
                                if (allSelected) {
                                  _selectedKeys.clear();
                                } else {
                                  _selectedKeys
                                    ..clear()
                                    ..addAll(validKeys);
                                }
                              }),
                              child: Padding(
                                padding: const EdgeInsets.only(right: AppSpacing.sm),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Checkbox(
                                      value: allSelected,
                                      onChanged: (value) => setState(() {
                                        if (value ?? false) {
                                          _selectedKeys
                                            ..clear()
                                            ..addAll(validKeys);
                                        } else {
                                          _selectedKeys.clear();
                                        }
                                      }),
                                    ),
                                    Text('Tất cả', style: theme.bodyMedium),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                children: [
                                  Text('Tạm tính', style: theme.titleMedium),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    formatVnd(subtotal),
                                    style: theme.titleMedium?.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      // The fee depends on the address, known only at checkout.
                      Text(
                        'Phí vận chuyển tính khi thanh toán',
                        textAlign: TextAlign.right,
                        style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: 'Đặt hàng (${selectedItems.length})',
                        onPressed: selectedItems.isEmpty
                            ? null
                            : () => context.push(
                                RoutePaths.customerCheckout,
                                extra: CheckoutRequest(items: selectedItems),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: -1,
        onTabSelected: (index) => _goToShellTab(context, index),
        tabs: customerTabs,
      ),
    );
  }
}

/// One flat cart line: checkbox and image, then name with the line total at
/// the top right and the quantity stepper plus remove button underneath.
class _CartItemRow extends StatelessWidget {
  const _CartItemRow({
    required this.item,
    required this.selected,
    required this.onSelectedChanged,
    required this.onDecrease,
    required this.onIncrease,
    required this.onRemove,
    required this.onReduceToAvailable,
  });

  final CartItem item;
  final bool selected;
  final ValueChanged<bool> onSelectedChanged;

  /// Null when the quantity is 1.
  final VoidCallback? onDecrease;

  /// Null when the quantity is already at the stock limit.
  final VoidCallback? onIncrease;
  final VoidCallback onRemove;

  /// Set when the quantity exceeds what is left but some can still be bought.
  final VoidCallback? onReduceToAvailable;

  static const _imageSize = 80.0;
  static final _buttonStyle = IconButton.styleFrom(
    minimumSize: const Size(36, 40),
    padding: EdgeInsets.zero,
    // Otherwise each button is padded back out to 48dp wide.
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final imageUrl = item.product.imageUrl;
    final details = [
      if (item.product.brand.isNotEmpty) item.product.brand,
      if (item.unit != null) item.unit!.label,
    ].join(' · ');
    final available = item.availableQuantity;
    final problem = item.purchasable
        ? null
        : onReduceToAvailable != null
        ? 'Chỉ còn $available'
        : available == 0
        ? 'Hết hàng'
        : 'Ngừng bán';
    final listPrice = item.unit?.listPrice;
    final discounted = item.expiryDiscountedQuantity;
    final regular = item.quantity - discounted;
    // Opaque, so the swipe-to-delete red doesn't show through the row.
    return ColoredBox(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.base),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // As tall as the image, so the box lines up with its middle.
            SizedBox(
              height: _imageSize,
              child: Checkbox(
                value: selected,
                onChanged: item.purchasable ? (value) => onSelectedChanged(value ?? false) : null,
              ),
            ),
            Opacity(
              opacity: item.purchasable ? 1 : 0.4,
              child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox.square(
                dimension: _imageSize,
                child: imageUrl == null
                    ? const _CartItemImagePlaceholder()
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) =>
                            progress == null ? child : const _CartItemImagePlaceholder(),
                        errorBuilder: (context, error, stackTrace) => const _CartItemImagePlaceholder(),
                      ),
              ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.product.name,
                          style: item.purchasable
                              ? theme.titleSmall
                              : theme.titleSmall?.copyWith(color: AppColors.mutedForeground),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatVnd(item.subtotal),
                            style: theme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: item.purchasable ? null : AppColors.mutedForeground,
                            ),
                          ),
                          if (listPrice != null && listPrice * item.quantity > item.subtotal)
                            Text(
                              formatVnd(listPrice * item.quantity),
                              style: muted?.copyWith(decoration: TextDecoration.lineThrough),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(details, style: muted, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  if (discounted > 0) ...[
                    Text(
                      '$discounted × ${formatVnd(item.unit!.expiryDiscountPrice!)} · Giảm giá cận hạn',
                      style: muted?.copyWith(color: AppColors.warning),
                    ),
                    if (regular > 0) Text('$regular × ${formatVnd(item.unitPrice)}', style: muted),
                  ] else if (item.quantity > 1)
                    Text('${formatVnd(item.unitPrice)} × ${item.quantity}', style: muted),
                  if (problem != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      children: [
                        Text(problem, style: theme.bodySmall?.copyWith(color: AppColors.destructive)),
                        if (onReduceToAvailable != null)
                          TextButton(onPressed: onReduceToAvailable, child: Text('Đặt về $available')),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Giảm số lượng',
                              style: _buttonStyle,
                              icon: const Icon(Icons.remove, size: 18),
                              onPressed: onDecrease,
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 28),
                              child: Text('${item.quantity}', textAlign: TextAlign.center, style: theme.titleSmall),
                            ),
                            IconButton(
                              tooltip: 'Tăng số lượng',
                              style: _buttonStyle,
                              icon: const Icon(Icons.add, size: 18),
                              onPressed: onIncrease,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Xóa khỏi giỏ',
                        style: _buttonStyle,
                        icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.destructive),
                        onPressed: onRemove,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// First-load placeholder mirroring the cart: flat rows (checkbox, image,
/// name and price, stepper) and the checkout bar.
class _CartSkeleton extends StatelessWidget {
  const _CartSkeleton();

  static const _row = Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.base),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 48, height: 80, child: Center(child: AppSkeleton(width: 18, height: 18, borderRadius: 4))),
        AppSkeleton(width: 80, height: 80, borderRadius: AppRadius.md),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: AppSkeleton(height: 14, borderRadius: 7)),
                  SizedBox(width: AppSpacing.base),
                  AppSkeleton(width: 64, height: 14, borderRadius: 7),
                ],
              ),
              SizedBox(height: AppSpacing.sm),
              Align(alignment: Alignment.centerLeft, child: AppSkeleton(width: 96, height: 12, borderRadius: 6)),
              SizedBox(height: AppSpacing.md),
              Align(alignment: Alignment.centerRight, child: AppSkeleton(width: 140, height: 40)),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải giỏ hàng',
      liveRegion: true,
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(right: AppSpacing.base),
              itemCount: 3,
              separatorBuilder: (_, _) => const Divider(height: 1, color: AppColors.border),
              itemBuilder: (_, _) => _row,
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.base),
            child: Column(
              children: [
                Row(
                  children: [
                    AppSkeleton(width: 72, height: 14, borderRadius: 7),
                    Spacer(),
                    AppSkeleton(width: 140, height: 16, borderRadius: 8),
                  ],
                ),
                SizedBox(height: AppSpacing.md),
                AppSkeleton(height: 40, borderRadius: AppRadius.md),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartItemImagePlaceholder extends StatelessWidget {
  const _CartItemImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.shopping_bag_outlined, size: 20, color: AppColors.mutedForeground),
    );
  }
}
