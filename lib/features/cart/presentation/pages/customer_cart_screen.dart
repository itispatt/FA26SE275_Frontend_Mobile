import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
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
  Widget build(BuildContext context) {
    final controller = CartScope.of(context);
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giỏ hàng'),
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

          // Drop selections for lines no longer in the cart (removed via
          // swipe or quantity reaching 0) so a stale key never lingers.
          final validKeys = cart.items.map(_keyOf).toSet();
          _selectedKeys.retainWhere(validKeys.contains);
          final selectedItems = cart.items.where((item) => _selectedKeys.contains(_keyOf(item))).toList();
          final allSelected = _selectedKeys.length == cart.items.length;
          final subtotal = selectedItems.fold<double>(0, (sum, item) => sum + item.subtotal);
          final shippingFee = controller.shippingFeeFor(selectedItems);
          final total = subtotal + shippingFee;

          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    final key = _keyOf(item);
                    final selected = _selectedKeys.contains(key);
                    final limit = item.product.cartLimitFor(item.unit);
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
                        decoration: BoxDecoration(
                          color: AppColors.destructive,
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                        ),
                        child: const Icon(Icons.delete_outline, color: AppColors.destructiveForeground),
                      ),
                      child: _CartItemCard(
                        item: item,
                        selected: selected,
                        onSelectedChanged: (value) => setState(() {
                          if (value) {
                            _selectedKeys.add(key);
                          } else {
                            _selectedKeys.remove(key);
                          }
                        }),
                        // Quantity 0 removes the line.
                        onDecrease: () =>
                            controller.updateQuantity(item.product.id, item.quantity - 1, unit: item.unit),
                        onIncrease: limit != null && item.quantity >= limit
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
                      if (selectedItems.isNotEmpty) ...[
                        Row(
                          children: [
                            Text('Tạm tính', style: theme.bodyMedium),
                            const Spacer(),
                            Text(formatVnd(subtotal), style: theme.bodyMedium),
                          ],
                        ),
                        Row(
                          children: [
                            Text('Phí vận chuyển', style: theme.bodyMedium),
                            const Spacer(),
                            Text(formatVnd(shippingFee), style: theme.bodyMedium),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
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
                          const Spacer(),
                          Text('Tổng cộng', style: theme.titleMedium),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            formatVnd(total),
                            style: theme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                          ),
                        ],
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

/// One cart line: checkbox, image and name on top; line total and quantity
/// stepper on their own row below so neither squeezes the name.
class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.selected,
    required this.onSelectedChanged,
    required this.onDecrease,
    required this.onIncrease,
  });

  final CartItem item;
  final bool selected;
  final ValueChanged<bool> onSelectedChanged;
  final VoidCallback onDecrease;

  /// Null when the quantity is already at the stock limit.
  final VoidCallback? onIncrease;

  static const _imageSize = 80.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final imageUrl = item.product.imageUrl;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // As tall as the image, so the box lines up with its middle.
          SizedBox(
            height: _imageSize,
            child: Checkbox(value: selected, onChanged: (value) => onSelectedChanged(value ?? false)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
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
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.product.brand.isNotEmpty)
                            Text(
                              item.product.brand,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted?.copyWith(fontSize: AppTypography.xs),
                            ),
                          Text(item.product.name, style: theme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                          if (item.unit != null) ...[
                            const SizedBox(height: AppSpacing.xs),
                            Text(item.unit!.label, style: muted),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatVnd(item.subtotal),
                            style: theme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                          ),
                          if (item.quantity > 1) Text('${formatVnd(item.unitPrice)} × ${item.quantity}', style: muted),
                        ],
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            // A trash icon warns that this tap removes the line.
                            tooltip: item.quantity <= 1 ? 'Xóa khỏi giỏ' : 'Giảm số lượng',
                            icon: Icon(item.quantity <= 1 ? Icons.delete_outline : Icons.remove, size: 18),
                            onPressed: onDecrease,
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 28),
                            child: Text('${item.quantity}', textAlign: TextAlign.center, style: theme.titleSmall),
                          ),
                          IconButton(
                            tooltip: 'Tăng số lượng',
                            icon: const Icon(Icons.add, size: 18),
                            onPressed: onIncrease,
                          ),
                        ],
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
