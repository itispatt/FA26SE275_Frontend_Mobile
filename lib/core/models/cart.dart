import 'product.dart';

class CartItem {
  const CartItem({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  double get subtotal => product.price * quantity;

  CartItem copyWith({int? quantity}) => CartItem(product: product, quantity: quantity ?? this.quantity);

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      product: Product.fromJson(json['product'] as Map<String, dynamic>),
      quantity: (json['quantity'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => {'product': product.toJson(), 'quantity': quantity};
}

class Cart {
  const Cart({this.items = const [], this.shippingFee = 0});

  final List<CartItem> items;
  final double shippingFee;

  double get subtotal => items.fold(0, (sum, item) => sum + item.subtotal);
  double get total => subtotal + shippingFee;
  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);

  factory Cart.fromJson(Map<String, dynamic> json) {
    return Cart(
      items: (json['items'] as List? ?? const []).map((e) => CartItem.fromJson(e as Map<String, dynamic>)).toList(),
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'items': items.map((e) => e.toJson()).toList(),
        'shippingFee': shippingFee,
      };
}
