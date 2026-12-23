import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/routing/route_paths.dart';
import '../../core/theme/app_colors.dart';
import '../../features/cart/presentation/cart_scope.dart';

/// Cart entry point shown in the shop tab's [AppBar]; badges the current
/// item count since cart is no longer a bottom-nav tab.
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
            child: const Icon(Icons.shopping_cart_outlined),
          ),
        );
      },
    );
  }
}

/// Cart entry point as a floating action button, pinned to the bottom-right
/// of the shop screen — takes the cart's old spot in the AppBar, which now
/// instead links to the wholesale request-quote flow. Always visible (even
/// at 0 items) so it's a stable, predictable way back to the cart.
class CartFab extends StatelessWidget {
  const CartFab({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = CartScope.of(context);
    return AnimatedBuilder(
      animation: cart,
      builder: (context, _) {
        final count = cart.cart.itemCount;
        return FloatingActionButton(
          tooltip: 'Giỏ hàng',
          onPressed: () => context.push(RoutePaths.customerCart),
          backgroundColor: AppColors.primary,
          // Amber, not the theme's primary: the badge sits on the primary-coloured button.
          child: Badge(
            label: Text('$count'),
            isLabelVisible: count > 0,
            backgroundColor: AppColors.secondary,
            textColor: AppColors.secondaryForeground,
            child: const Icon(Icons.shopping_cart_outlined, color: AppColors.primaryForeground),
          ),
        );
      },
    );
  }
}
