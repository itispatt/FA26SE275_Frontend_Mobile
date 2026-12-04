/// `POST /api/v1/payments/orders/{orderId}/payos-link` (`PayosLinkResponse`).
class PayosLink {
  const PayosLink({required this.paymentId, this.checkoutUrl});

  final String paymentId;

  /// Null (or blank) when the backend reports the order as already paid —
  /// there is nothing to open then.
  final String? checkoutUrl;

  bool get isAlreadyPaid => checkoutUrl == null || checkoutUrl!.trim().isEmpty;
}
