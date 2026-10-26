import '../../../products/domain/entities/product.dart';

/// Local-only entities — the cart has no backend concept yet (no fromJson
/// needed), it only becomes a real resource once checkout creates an [Order].
class CartItem {
  const CartItem({required this.product, required this.quantity, this.unit});

  final Product product;
  final int quantity;

  /// The unit selected when this line was added (defaults to the product's
  /// base unit in [CartController.addProduct]) — `null` only for a
  /// unit-less product, which checkout can't actually submit since the
  /// backend requires a `productUnitId` per line.
  final ProductUnit? unit;

  double get unitPrice => unit?.price ?? product.price;
  double get subtotal => unitPrice * quantity;

  CartItem copyWith({int? quantity}) => CartItem(product: product, quantity: quantity ?? this.quantity, unit: unit);
}

class Cart {
  const Cart({this.items = const [], this.shippingFee = 0});

  final List<CartItem> items;
  final double shippingFee;

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get total => subtotal + shippingFee;
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
}

/// What checkout should order: either a subset the customer ticked on the
/// cart screen ([isBuyNow] false — those lines get removed from the shared
/// cart once the order succeeds, leaving anything left unchecked), or a
/// single ad-hoc line from product detail's "Mua ngay" ([isBuyNow] true —
/// never touches the shared cart at all, since it was never added to it).
class CheckoutRequest {
  const CheckoutRequest({required this.items, this.isBuyNow = false});

  final List<CartItem> items;
  final bool isBuyNow;
}
