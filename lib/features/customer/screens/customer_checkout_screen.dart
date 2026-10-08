import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/cart/cart_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_input.dart';

class CustomerCheckoutScreen extends StatefulWidget {
  const CustomerCheckoutScreen({super.key});

  @override
  State<CustomerCheckoutScreen> createState() => _CustomerCheckoutScreenState();
}

class _CustomerCheckoutScreenState extends State<CustomerCheckoutScreen> {
  final _address = TextEditingController();
  String _paymentMethod = 'Cash on delivery';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() => _isSubmitting = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    CartScope.of(context).clear();
    setState(() => _isSubmitting = false);
    context.go(RoutePaths.customerOrderHistory);
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartScope.of(context).cart;
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Order summary', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in cart.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text('${item.product.name} x${item.quantity}')),
                        Text('${item.subtotal.toStringAsFixed(0)}₫'),
                      ],
                    ),
                  ),
                const Divider(),
                Row(
                  children: [
                    const Text('Total'),
                    const Spacer(),
                    Text(
                      '${cart.total.toStringAsFixed(0)}₫',
                      style: theme.titleMedium?.copyWith(color: AppColors.primary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppInput(controller: _address, label: 'Shipping address', hintText: 'Street, ward, city'),
          const SizedBox(height: AppSpacing.lg),
          Text('Payment method', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final method in const ['Cash on delivery', 'Bank transfer', 'E-wallet'])
            RadioListTile<String>(
              value: method,
              groupValue: _paymentMethod,
              title: Text(method),
              onChanged: (value) => setState(() => _paymentMethod = value!),
              contentPadding: EdgeInsets.zero,
            ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: _isSubmitting ? 'Placing order…' : 'Confirm order',
            isLoading: _isSubmitting,
            onPressed: cart.items.isEmpty || _isSubmitting ? null : _confirm,
          ),
        ],
      ),
    );
  }
}
