/// Built from the cart + checkout form; `OrderService.create` posts this
/// straight to the backend's `CreateOrderRequest`.
class CreateOrderItemDTO {
  const CreateOrderItemDTO({required this.productUnitId, required this.quantity});

  final String productUnitId;
  final int quantity;

  Map<String, dynamic> toJson() => {'productUnitId': productUnitId, 'quantity': quantity};
}

class CreateOrderDTO {
  const CreateOrderDTO({
    required this.items,
    required this.paymentMethod,
    required this.receiverName,
    required this.receiverPhone,
    required this.provinceCode,
    required this.districtCode,
    required this.wardCode,
    required this.addressDetail,
    required this.fullAddress,
    required this.shippingRateId,
    this.note = '',
    this.voucherCode,
  });

  final List<CreateOrderItemDTO> items;

  /// `'COD'` or `'PAYOS'`.
  final String paymentMethod;
  final String receiverName;
  final String receiverPhone;
  final String provinceCode;
  final String districtCode;
  final String wardCode;
  final String addressDetail;
  final String fullAddress;
  final String shippingRateId;
  final String note;

  /// Voucher the customer applied at checkout, or null for none. Left out of
  /// the body when null/blank rather than sent as an empty string.
  final String? voucherCode;

  Map<String, dynamic> toJson() => {
    'items': items.map((e) => e.toJson()).toList(),
    'paymentMethod': paymentMethod,
    'receiverName': receiverName,
    'receiverPhone': receiverPhone,
    'provinceCode': provinceCode,
    'districtCode': districtCode,
    'wardCode': wardCode,
    'addressDetail': addressDetail,
    'fullAddress': fullAddress,
    'shippingRateId': shippingRateId,
    'note': note,
    if (voucherCode != null && voucherCode!.trim().isNotEmpty) 'voucherCode': voucherCode!.trim(),
  };
}
