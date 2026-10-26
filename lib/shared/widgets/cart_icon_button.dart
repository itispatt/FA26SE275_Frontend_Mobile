import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/app_colors.dart';
import '../../features/cart/presentation/cart_scope.dart';

/// Cart entry point shown in every customer tab's [AppBar]; badges the
/// current item count since cart is no longer a bottom-nav tab.
class CartIconButton extends StatelessWidget {
  const CartIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = CartScope.of(context);
    return AnimatedBuilder(
      animation: cart,
      builder: (context, _) {
        final count = cart.cart.itemCount;
        return IconButton(
          tooltip: 'Giỏ hàng',
          onPressed: () => context.push(RoutePaths.customerCart),
          icon: Badge(
            label: Text('$count'),
            isLabelVisible: count > 0,
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.shopping_cart_outlined),
          ),
        );
      },
    );
  }
}
