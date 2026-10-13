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

  void addProduct(Product product, {int quantity = 1}) {
    final index = _items.indexWhere((item) => item.product.id == product.id);
    if (index == -1) {
      _items = [..._items, CartItem(product: product, quantity: quantity)];
    } else {
      _items = [..._items]..[index] = _items[index].copyWith(quantity: _items[index].quantity + quantity);
    }
    notifyListeners();
  }

  void updateQuantity(String productId, int quantity) {
    if (quantity <= 0) {
      removeProduct(productId);
      return;
    }
    final index = _items.indexWhere((item) => item.product.id == productId);
    if (index == -1) return;
    _items = [..._items]..[index] = _items[index].copyWith(quantity: quantity);
    notifyListeners();
  }

  void removeProduct(String productId) {
    _items = _items.where((item) => item.product.id != productId).toList();
    notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items = [];
    notifyListeners();
  }
}
