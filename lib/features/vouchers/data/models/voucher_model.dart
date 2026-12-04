import '../../domain/entities/voucher.dart';

DiscountType _discountTypeFromJson(String? value) {
  switch (value) {
    case 'PERCENT':
      return DiscountType.percent;
    default:
      // `FIXED_AMOUNT`, and anything the backend adds later: a flat amount is
      // the safer reading — it never over-promises a percentage cap.
      return DiscountType.fixedAmount;
  }
}

double? _doubleOrNull(Object? value) => (value as num?)?.toDouble();

DateTime? _dateOrNull(Object? value) => value is String ? DateTime.tryParse(value) : null;

class VoucherModel {
  const VoucherModel._();

  /// One element of `GET /vouchers/available`'s `data.content`.
  static Voucher fromJson(Map<String, dynamic> json) {
    return Voucher(
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      discountType: _discountTypeFromJson(json['discountType'] as String?),
      discountValue: _doubleOrNull(json['discountValue']) ?? 0,
      maxDiscountAmount: _doubleOrNull(json['maxDiscountAmount']),
      minOrderValue: _doubleOrNull(json['minOrderValue']) ?? 0,
      remainingQuantity: (json['remainingQuantity'] as num?)?.toInt(),
      maxUsagePerCustomer: (json['maxUsagePerCustomer'] as num?)?.toInt(),
      startDate: _dateOrNull(json['startDate']),
      endDate: _dateOrNull(json['endDate']),
    );
  }

  /// `data` of `POST /vouchers/validate`.
  static VoucherPreview previewFromJson(Map<String, dynamic> json) {
    return VoucherPreview(
      voucherId: json['voucherId'] as String? ?? '',
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      discountType: _discountTypeFromJson(json['discountType'] as String?),
      discountValue: _doubleOrNull(json['discountValue']) ?? 0,
      orderValue: _doubleOrNull(json['orderValue']) ?? 0,
      discountAmount: _doubleOrNull(json['discountAmount']) ?? 0,
      amountAfterVoucher: _doubleOrNull(json['amountAfterVoucher']) ?? 0,
    );
  }
}
