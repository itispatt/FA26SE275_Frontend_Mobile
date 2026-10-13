import 'package:flutter/widgets.dart';
import '../data/datasources/cart_controller.dart';

/// Exposes the app-wide [CartController] to any widget below it, mirroring
/// `AuthScope`.
class CartScope extends InheritedNotifier<CartController> {
  const CartScope({super.key, required CartController controller, required super.child}) : super(notifier: controller);

  static CartController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CartScope>();
    assert(scope != null, 'CartScope.of() called with no CartScope ancestor');
    return scope!.notifier!;
  }
}
