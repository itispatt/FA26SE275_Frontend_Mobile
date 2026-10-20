import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_bottom_nav.dart';
import '../../../customer/customer_shell.dart';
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

class CustomerCartScreen extends StatelessWidget {
  const CustomerCartScreen({super.key});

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
          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  itemCount: cart.items.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    return Dismissible(
                      key: ValueKey('${item.product.id}_${item.unit?.id}'),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => controller.removeProduct(item.product.id, unit: item.unit),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        color: AppColors.destructive,
                        child: const Icon(Icons.delete_outline, color: AppColors.destructiveForeground),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.product.name, style: theme.titleSmall),
                                Text(
                                  item.unit == null
                                      ? '${item.unitPrice.toStringAsFixed(0)}₫'
                                      : '${item.unit!.name} · ${item.unitPrice.toStringAsFixed(0)}₫',
                                  style: theme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => controller.updateQuantity(item.product.id, item.quantity - 1, unit: item.unit),
                          ),
                          Text('${item.quantity}', style: theme.titleMedium),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: item.product.stock > 0 && item.quantity >= item.product.stock
                                ? null
                                : () => controller.updateQuantity(item.product.id, item.quantity + 1, unit: item.unit),
                          ),
                          SizedBox(
                            width: 90,
                            child: Text(
                              '${item.subtotal.toStringAsFixed(0)}₫',
                              textAlign: TextAlign.right,
                              style: theme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.base),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text('Tạm tính', style: theme.bodyMedium),
                        const Spacer(),
                        Text('${cart.subtotal.toStringAsFixed(0)}₫', style: theme.bodyMedium),
                      ],
                    ),
                    Row(
                      children: [
                        Text('Phí vận chuyển', style: theme.bodyMedium),
                        const Spacer(),
                        Text('${cart.shippingFee.toStringAsFixed(0)}₫', style: theme.bodyMedium),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Text('Tổng cộng', style: theme.titleMedium),
                        const Spacer(),
                        Text('${cart.total.toStringAsFixed(0)}₫', style: theme.titleMedium?.copyWith(color: AppColors.primary)),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(label: 'Đặt hàng', onPressed: () => context.push(RoutePaths.customerCheckout)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: AppBottomNav(
          currentIndex: -1,
          onTabSelected: (index) => _goToShellTab(context, index),
          tabs: customerTabs,
        ),
      ),
    );
  }
}
