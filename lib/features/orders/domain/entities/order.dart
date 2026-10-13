import '../../../products/domain/entities/product.dart';

enum OrderStatus { pending, processing, shipping, completed, cancelled }

extension OrderStatusX on OrderStatus {
  bool get isCancellable => this == OrderStatus.pending || this == OrderStatus.processing;
  bool get canConfirmReceived => this == OrderStatus.shipping;
}

/// Never fetched/paginated independently of its parent [Order], so these stay
/// bare classes rather than separate top-level DTOs.
class OrderItem {
  const OrderItem({required this.product, required this.quantity, required this.unitPrice});

  final Product product;
  final int quantity;
  final double unitPrice;

  double get subtotal => unitPrice * quantity;
}

class ShipmentInfo {
  const ShipmentInfo({required this.provider, this.trackingCode});

  final String provider;
  final String? trackingCode;
}

class PaymentInfo {
  const PaymentInfo({required this.method, required this.status});

  final String method;
  final String status;
}

class Order {
  const Order({
    required this.id,
    required this.createdAt,
    required this.status,
    required this.items,
    required this.total,
    this.shippingAddress = '',
    this.note = '',
    this.shipment,
    this.payment,
  });

  final String id;
  final DateTime createdAt;
  final OrderStatus status;
  final List<OrderItem> items;
  final double total;
  final String shippingAddress;
  final String note;
  final ShipmentInfo? shipment;
  final PaymentInfo? payment;

  Order copyWith({OrderStatus? status}) {
    return Order(
      id: id,
      createdAt: createdAt,
      status: status ?? this.status,
      items: items,
      total: total,
      shippingAddress: shippingAddress,
      note: note,
      shipment: shipment,
      payment: payment,
    );
  }
}
