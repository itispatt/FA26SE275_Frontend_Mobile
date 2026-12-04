import 'package:flutter/foundation.dart';
import '../../../products/domain/entities/product.dart';
import '../../domain/entities/cart.dart';

/// In-memory cart shared across the customer area, mirroring the shape of
/// `AuthSession` (a [ChangeNotifier] read via an `InheritedNotifier` scope).
/// Stays local-only (no service/DTO split) until checkout creates a real
/// [Order] via `OrderService.create`.
class CartController extends ChangeNotifier {
  List<CartItem> _items = [];
  static const _shippingFee = 25000.0;

  Cart get cart => Cart(items: List.unmodifiable(_items), shippingFee: _items.isEmpty ? 0 : _shippingFee);

  /// Shipping fee for an arbitrary (e.g. ticked-only) subset of [_items],
  /// such as the cart screen's selection — same flat fee, waived when
  /// nothing's selected.
  double shippingFeeFor(List<CartItem> items) => items.isEmpty ? 0 : _shippingFee;

  /// Lines are keyed by product **and** unit — the same product added with
  /// a different unit (e.g. "1kg" vs "25kg") is a distinct line, since each
  /// unit has its own price and maps to a different `productUnitId` at
  /// checkout.
  void addProduct(Product product, {int quantity = 1, ProductUnit? unit}) {
    final resolvedUnit = unit ?? product.defaultUnit;
    final index = _items.indexWhere((item) => item.product.id == product.id && item.unit?.id == resolvedUnit?.id);
    // Stock is in base units, so the cap depends on the unit's size.
    final maxQty = product.cartLimitFor(resolvedUnit);
    if (index == -1) {
      final cappedQuantity = maxQty != null ? quantity.clamp(1, maxQty) : quantity;
      _items = [..._items, CartItem(product: product, quantity: cappedQuantity, unit: resolvedUnit)];
    } else {
      final newQuantity = _items[index].quantity + quantity;
      final cappedQuantity = maxQty != null ? newQuantity.clamp(1, maxQty) : newQuantity;
      _items = [..._items]..[index] = _items[index].copyWith(quantity: cappedQuantity);
    }
    notifyListeners();
  }

  void updateQuantity(String productId, int quantity, {ProductUnit? unit}) {
    if (quantity <= 0) {
      removeProduct(productId, unit: unit);
      return;
    }
    final index = _items.indexWhere((item) => item.product.id == productId && item.unit?.id == unit?.id);
    if (index == -1) return;
    final maxQty = _items[index].product.cartLimitFor(_items[index].unit);
    final cappedQuantity = maxQty != null ? quantity.clamp(1, maxQty) : quantity;
    _items = [..._items]..[index] = _items[index].copyWith(quantity: cappedQuantity);
    notifyListeners();
  }

  void removeProduct(String productId, {ProductUnit? unit}) {
    _items = _items.where((item) => !(item.product.id == productId && item.unit?.id == unit?.id)).toList();
    notifyListeners();
  }

  /// Removes exactly the given (product, unit) lines — used after an order
  /// is placed for a ticked subset of the cart, leaving anything the
  /// customer left unchecked in place.
  void removeItems(List<CartItem> items) {
    final keys = items.map((item) => (item.product.id, item.unit?.id)).toSet();
    _items = _items.where((item) => !keys.contains((item.product.id, item.unit?.id))).toList();
    notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items = [];
    notifyListeners();
  }
}
