import '../domain/entities/order.dart';

/// Re-reads an order until it leaves `AWAITING_PAYMENT`.
///
/// PayOS confirms a payment to the backend through a webhook, which can land
/// a few seconds after the customer closes the payment page — so right after
/// paying, the order may still say `AWAITING_PAYMENT`. The first check is
/// immediate; later ones wait [interval]. A failed read is treated as
/// transient and retried, never thrown.
///
/// [onUpdate] receives every order read. Stops early, returning the last order
/// read (or null if none), as soon as [isCancelled] turns true — e.g. the
/// screen was closed or a newer poll started.
Future<Order?> pollUntilPaid({
  required Future<Order> Function() fetch,
  int maxAttempts = 6,
  Duration interval = const Duration(seconds: 3),
  bool Function()? isCancelled,
  void Function(Order order)? onUpdate,
}) async {
  Order? last;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    if (attempt > 0) await Future<void>.delayed(interval);
    if (isCancelled?.call() ?? false) return last;
    try {
      final order = await fetch();
      if (isCancelled?.call() ?? false) return last;
      last = order;
      onUpdate?.call(order);
      if (order.status != OrderStatus.awaitingPayment) return order;
    } catch (_) {
      // Transient (offline, 5xx): the next attempt may succeed.
    }
  }
  return last;
}
