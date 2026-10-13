import '../../../products/data/models/product_model.dart';
import '../../domain/entities/order.dart';

OrderStatus _statusFromJson(String? value) {
  return OrderStatus.values.firstWhere((s) => s.name == value, orElse: () => OrderStatus.pending);
}

class OrderItemModel {
  const OrderItemModel({required this.product, required this.quantity, required this.unitPrice});

  final ProductModel product;
  final int quantity;
  final double unitPrice;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      product: ProductModel.fromJson(json['product'] as Map<String, dynamic>),
      quantity: (json['quantity'] as num).toInt(),
      unitPrice: (json['unitPrice'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {'product': product.toJson(), 'quantity': quantity, 'unitPrice': unitPrice};

  OrderItem toEntity() => OrderItem(product: product.toEntity(), quantity: quantity, unitPrice: unitPrice);
}

class ShipmentInfoModel {
  const ShipmentInfoModel({required this.provider, this.trackingCode});

  final String provider;
  final String? trackingCode;

  factory ShipmentInfoModel.fromJson(Map<String, dynamic> json) {
    return ShipmentInfoModel(provider: json['provider'] as String, trackingCode: json['trackingCode'] as String?);
  }

  Map<String, dynamic> toJson() => {'provider': provider, 'trackingCode': trackingCode};

  ShipmentInfo toEntity() => ShipmentInfo(provider: provider, trackingCode: trackingCode);
}

class PaymentInfoModel {
  const PaymentInfoModel({required this.method, required this.status});

  final String method;
  final String status;

  factory PaymentInfoModel.fromJson(Map<String, dynamic> json) {
    return PaymentInfoModel(method: json['method'] as String, status: json['status'] as String);
  }

  Map<String, dynamic> toJson() => {'method': method, 'status': status};

  PaymentInfo toEntity() => PaymentInfo(method: method, status: status);
}

class OrderModel {
  const OrderModel({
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
  final List<OrderItemModel> items;
  final double total;
  final String shippingAddress;
  final String note;
  final ShipmentInfoModel? shipment;
  final PaymentInfoModel? payment;

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: _statusFromJson(json['status'] as String?),
      items: (json['items'] as List? ?? const []).map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toDouble(),
      shippingAddress: json['shippingAddress'] as String? ?? '',
      note: json['note'] as String? ?? '',
      shipment: json['shipment'] == null ? null : ShipmentInfoModel.fromJson(json['shipment'] as Map<String, dynamic>),
      payment: json['payment'] == null ? null : PaymentInfoModel.fromJson(json['payment'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'items': items.map((e) => e.toJson()).toList(),
    'total': total,
    'shippingAddress': shippingAddress,
    'note': note,
    'shipment': shipment?.toJson(),
    'payment': payment?.toJson(),
  };

  OrderModel copyWith({OrderStatus? status}) {
    return OrderModel(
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

  Order toEntity() {
    return Order(
      id: id,
      createdAt: createdAt,
      status: status,
      items: items.map((e) => e.toEntity()).toList(),
      total: total,
      shippingAddress: shippingAddress,
      note: note,
      shipment: shipment?.toEntity(),
      payment: payment?.toEntity(),
    );
  }
}
