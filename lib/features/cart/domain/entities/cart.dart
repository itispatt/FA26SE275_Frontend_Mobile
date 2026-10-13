import '../../../products/domain/entities/product.dart';

/// Local-only entities — the cart has no backend concept yet (no fromJson
/// needed), it only becomes a real resource once checkout creates an [Order].
class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  double get subtotal => product.price * quantity;

  CartItem copyWith({int? quantity}) => CartItem(product: product, quantity: quantity ?? this.quantity);
}

class Cart {
  const Cart({this.items = const [], this.shippingFee = 0});

  final List<CartItem> items;
  final double shippingFee;

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get total => subtotal + shippingFee;
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
}
