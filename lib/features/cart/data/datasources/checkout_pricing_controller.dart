import 'package:flutter/foundation.dart';
import '../../../../core/api/order_service.dart';
import '../../../../core/api/voucher_service.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../orders/data/models/create_order_dto.dart';
import '../../../orders/domain/entities/expected_points.dart';
import '../../../vouchers/domain/entities/voucher.dart';

/// What the customer pays at checkout: goods after the voucher, plus
/// shipping. The voucher can never push the goods below zero (the backend
/// caps the discount at the goods total too), so a voucher bigger than the
/// cart leaves just the shipping fee.
///
/// This is an on-screen estimate — the figure actually charged is
/// `OrderResponse.total`, read from the order after it is created.
double checkoutTotal({
  required double subtotal,
  required double voucherDiscount,
  required double shippingFee,
}) {
  final goods = subtotal - voucherDiscount;
  return (goods < 0 ? 0 : goods) + shippingFee;
}

/// Voucher + expected-points state for the checkout screen.
///
/// Both come from the backend (`/vouchers/validate`, `/orders/preview-points`)
/// and neither is recomputed here. They depend only on the order's items and
/// the voucher — not on the address, shipping rate or payment method — so the
/// checkout screen calls this once on open and again only when the voucher
/// changes, never on every form edit.
///
/// Responses can arrive out of order (open-screen points request still in
/// flight while the customer applies a voucher), so each points request takes
/// a ticket and only the latest one may write its result.
class CheckoutPricingController extends ChangeNotifier {
  CheckoutPricingController({
    required List<CreateOrderItemDTO> items,
    VoucherService? voucherService,
    OrderService? orderService,
  }) : items = List.unmodifiable(items),
       _voucherService = voucherService ?? VoucherService(),
       _orderService = orderService ?? OrderService();

  /// The order lines. Empty (e.g. a line without a unit) disables every
  /// request — there is nothing the backend could price.
  final List<CreateOrderItemDTO> items;
  final VoucherService _voucherService;
  final OrderService _orderService;

  VoucherPreview? _voucher;
  ExpectedPoints? _points;
  bool _isApplying = false;
  bool _isLoadingPoints = false;
  bool _pointsFailed = false;
  int _ticket = 0;

  /// Bumped by [removeVoucher]; a `/validate` reply that comes back after the
  /// voucher was removed belongs to a choice the customer already withdrew.
  int _voucherEpoch = 0;
  bool _disposed = false;

  /// The voucher the customer applied and the backend validated, or null.
  VoucherPreview? get voucher => _voucher;
  bool get hasVoucher => _voucher != null;

  /// Code to send on `POST /orders`; null when no voucher is applied.
  String? get voucherCode => _voucher?.code;

  /// Estimated discount, 0 without a voucher.
  double get voucherDiscount => _voucher?.discountAmount ?? 0;

  /// Expected points, or null while unknown (not yet loaded, loading, or the
  /// preview request failed).
  ExpectedPoints? get points => _points;
  bool get isApplying => _isApplying;
  bool get isLoadingPoints => _isLoadingPoints;
  bool get pointsFailed => _pointsFailed;

  /// Loads the expected points for the current voucher (none on first open).
  Future<void> loadPoints() => _loadPoints(++_ticket);

  /// Validates [code] against the order's items and, if the backend accepts
  /// it, applies it and refreshes the points. Returns a Vietnamese error
  /// message, or null on success.
  ///
  /// A rejected code leaves whatever voucher was already applied in place —
  /// that one was validated and is still what gets sent on the order.
  Future<String?> applyVoucher(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return 'Vui lòng nhập mã giảm giá.';
    if (items.isEmpty) return 'Chưa có sản phẩm hợp lệ để áp dụng mã giảm giá.';
    if (_isApplying) return 'Đang kiểm tra mã giảm giá, vui lòng đợi.';

    _isApplying = true;
    final epoch = _voucherEpoch;
    _notify();
    try {
      final preview = await _voucherService.validate(
        code: trimmed,
        items: items,
      );
      if (_disposed || epoch != _voucherEpoch) return null;
      _voucher = preview;
      final ticket = ++_ticket;
      _notify();
      await _loadPoints(ticket);
      return null;
    } catch (e) {
      return apiErrorMessage(e, fallback: 'Không áp dụng được mã giảm giá.');
    } finally {
      _isApplying = false;
      _notify();
    }
  }

  /// Drops the voucher and recomputes the points without it. No `/validate`
  /// call — there is no code to check. Also used after `POST /orders` was
  /// rejected because of the voucher, so the next attempt omits it.
  Future<void> removeVoucher() {
    _voucherEpoch++;
    _voucher = null;
    final ticket = ++_ticket;
    _notify();
    return _loadPoints(ticket);
  }

  Future<void> _loadPoints(int ticket) async {
    if (items.isEmpty) return;
    _isLoadingPoints = true;
    _pointsFailed = false;
    _notify();
    try {
      final result = await _orderService.previewPoints(
        items: items,
        voucherCode: _voucher?.code,
      );
      if (_disposed || ticket != _ticket) return;
      _points = result;
    } catch (_) {
      if (_disposed || ticket != _ticket) return;
      // The voucher stays applied — only the points line is unavailable.
      _points = null;
      _pointsFailed = true;
    }
    _isLoadingPoints = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
