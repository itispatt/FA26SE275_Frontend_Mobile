import '../../../orders/domain/entities/line_pricing.dart';
import '../../../products/domain/entities/product.dart';

/// Client-side cart entities. For a signed-in customer the lines come from
/// `/api/v1/carts`; a guest's are built from the product being added.
class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
    this.unit,
    this.purchasable = true,
    this.availableQuantity,
  });

  final Product product;
  final int quantity;

  /// The unit selected when this line was added (defaults to the product's
  /// base unit in [CartController.addProduct]) — `null` only for a
  /// unit-less product, which checkout can't actually submit since the
  /// backend requires a `productUnitId` per line.
  final ProductUnit? unit;

  /// False when the server says this line can't be ordered as it stands.
  final bool purchasable;

  /// Most of this unit the server can sell now; null for a guest line.
  final int? availableQuantity;

  double get unitPrice => unit?.price ?? product.price;

  /// How many of this line are cheaper because they expire soon.
  int get expiryDiscountedQuantity => unit?.discountedQuantity(quantity) ?? 0;

  /// Not always `unitPrice * quantity`: see [ProductUnit.totalFor]. Equals the
  /// server's `subtotal` once the quantity is synced. Computed here because the
  /// quantity changes before the server answers, and a buy-now line never
  /// reaches the server cart.
  double get subtotal => unit?.totalFor(quantity) ?? product.price * quantity;

  /// [subtotal] split by price, for display.
  LinePricing get pricing => LinePricing(
    quantity: quantity,
    unitPrice: unitPrice,
    lineTotal: subtotal,
    originalUnitPrice: unit?.listPrice,
    appliedDiscountPercent: product.discountPercent,
    expiryDiscountQuantity: expiryDiscountedQuantity,
    expiryDiscountUnitPrice: unit?.expiryDiscountPrice,
  );

  CartItem copyWith({int? quantity}) => CartItem(
    product: product,
    quantity: quantity ?? this.quantity,
    unit: unit,
    purchasable: purchasable,
    availableQuantity: availableQuantity,
  );
}

class Cart {
  const Cart({this.items = const []});

  final List<CartItem> items;

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
}

/// What checkout pops with when it closes by itself; null when the customer
/// left or the order was placed.
enum CheckoutResult {
  /// The order was refused because prices or stock changed.
  pricesChanged,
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
