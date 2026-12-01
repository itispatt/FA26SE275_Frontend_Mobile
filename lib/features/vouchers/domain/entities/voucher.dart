/// Mirrors the backend's `DiscountType` enum (`voucher/enums/DiscountType.java`).
/// `percent` takes `discountValue` as a percentage (capped by
/// `Voucher.maxDiscountAmount`); `fixedAmount` takes it as a flat đồng amount.
enum DiscountType { percent, fixedAmount }

/// One row of `GET /api/v1/vouchers/available` (`VoucherSummaryResponse`).
class Voucher {
  const Voucher({
    required this.id,
    required this.code,
    required this.name,
    required this.discountType,
    required this.discountValue,
    this.description = '',
    this.maxDiscountAmount,
    this.minOrderValue = 0,
    this.remainingQuantity,
    this.maxUsagePerCustomer,
    this.startDate,
    this.endDate,
  });

  final String id;
  final String code;
  final String name;
  final String description;
  final DiscountType discountType;
  final double discountValue;

  /// Only set for [DiscountType.percent]; null for a fixed amount.
  final double? maxDiscountAmount;

  /// 0 when the voucher has no minimum.
  final double minOrderValue;
  final int? remainingQuantity;
  final int? maxUsagePerCustomer;
  final DateTime? startDate;
  final DateTime? endDate;

  /// Whether a cart worth [orderValue] meets the voucher's minimum. Only a UI
  /// hint — the backend's `VOUCHER_MIN_ORDER_NOT_MET` is the real check.
  bool meetsMinOrder(double orderValue) => orderValue >= minOrderValue;
}

/// `POST /api/v1/vouchers/validate` result (`VoucherPreviewResponse`).
///
/// [discountAmount] is an estimate for the cart as it was at validation time.
/// The figure that was actually charged is `OrderResponse.voucherDiscountAmount`.
class VoucherPreview {
  const VoucherPreview({
    required this.voucherId,
    required this.code,
    required this.name,
    required this.discountType,
    required this.discountValue,
    required this.orderValue,
    required this.discountAmount,
    required this.amountAfterVoucher,
  });

  final String voucherId;
  final String code;
  final String name;
  final DiscountType discountType;
  final double discountValue;

  /// Goods total the voucher was computed on — excludes shipping.
  final double orderValue;
  final double discountAmount;
  final double amountAfterVoucher;
}

/// One page of `GET /vouchers/available`.
class VoucherPage {
  const VoucherPage({required this.data, required this.hasNextPage, required this.totalCount});

  final List<Voucher> data;
  final bool hasNextPage;
  final int totalCount;
}
