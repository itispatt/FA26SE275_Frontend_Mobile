import 'product.dart';

enum OrderStatus { pending, processing, shipping, completed, cancelled }

OrderStatus _statusFromJson(String? value) {
  return OrderStatus.values.firstWhere((s) => s.name == value, orElse: () => OrderStatus.pending);
}

extension OrderStatusX on OrderStatus {
  bool get isCancellable => this == OrderStatus.pending || this == OrderStatus.processing;
  bool get canConfirmReceived => this == OrderStatus.shipping;
}

class OrderItem {
  const OrderItem({required this.product, required this.quantity, required this.unitPrice});

  final Product product;
  final int quantity;
  final double unitPrice;

  double get subtotal => unitPrice * quantity;

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      product: Product.fromJson(json['product'] as Map<String, dynamic>),
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: (json['unitPrice'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'product': product.toJson(),
        'quantity': quantity,
        'unitPrice': unitPrice,
      };
}

class Order {
  const Order({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.items,
    required this.total,
    this.shippingAddress = '',
  });

  final String id;
  final DateTime createdAt;
  final OrderStatus status;
  final List<OrderItem> items;
  final double total;
  final String shippingAddress;

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: _statusFromJson(json['status'] as String?),
      items: (json['items'] as List? ?? const []).map((e) => OrderItem.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toDouble(),
      shippingAddress: json['shippingAddress'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'items': items.map((e) => e.toJson()).toList(),
        'total': total,
        'shippingAddress': shippingAddress,
      };
}
