/// Built from the cart at checkout; `OrderService.create` turns this into a
/// persisted [Order].
class CreateOrderItemDTO {
  const CreateOrderItemDTO({required this.productId, required this.quantity, required this.unitPrice});

  final String productId;
  final int quantity;
  final double unitPrice;

  Map<String, dynamic> toJson() => {'productId': productId, 'quantity': quantity, 'unitPrice': unitPrice};
}

class CreateOrderDTO {
  const CreateOrderDTO({
    required this.items,
    required this.shippingAddress,
    required this.paymentMethod,
    this.note = '',
  });

  final List<CreateOrderItemDTO> items;
  final String shippingAddress;
  final String paymentMethod;
  final String note;

  Map<String, dynamic> toJson() => {
    'items': items.map((e) => e.toJson()).toList(),
    'shippingAddress': shippingAddress,
    'paymentMethod': paymentMethod,
    'note': note,
  };
}
