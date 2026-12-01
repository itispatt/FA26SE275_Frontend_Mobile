import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/orders/data/order_payment_poller.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order.dart';

Order _order(OrderStatus status) => Order(
  id: 'o-1',
  code: 'ORD-1',
  status: status,
  paymentMethod: OrderPaymentMethod.payos,
  createdAt: DateTime(2026, 12, 1),
  items: const [],
  productsPrice: 100000,
  shippingFee: 20000,
  total: 120000,
);

/// Hands back [statuses] one per call (repeating the last), counting calls.
({Future<Order> Function() fetch, int Function() calls}) _sequence(List<Object> steps) {
  var calls = 0;
  Future<Order> fetch() async {
    final step = steps[calls < steps.length ? calls : steps.length - 1];
    calls++;
    if (step is Exception) throw step;
    return _order(step as OrderStatus);
  }

  return (fetch: fetch, calls: () => calls);
}

const _fast = Duration(milliseconds: 1);

void main() {
  test('returns at once when the order is already past AWAITING_PAYMENT', () async {
    final seq = _sequence([OrderStatus.pending]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: const Duration(hours: 1));

    expect(result!.status, OrderStatus.pending);
    expect(seq.calls(), 1, reason: 'the first check is immediate, no waiting');
  });

  test('keeps re-reading while AWAITING_PAYMENT and stops once the webhook has landed', () async {
    final seq = _sequence([OrderStatus.awaitingPayment, OrderStatus.awaitingPayment, OrderStatus.pending]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast);

    expect(result!.status, OrderStatus.pending);
    expect(seq.calls(), 3);
  });

  test('gives up after maxAttempts and returns the last order read', () async {
    final seq = _sequence([OrderStatus.awaitingPayment]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast, maxAttempts: 4);

    expect(result!.status, OrderStatus.awaitingPayment);
    expect(seq.calls(), 4);
  });

  test('a failed read is retried, not thrown', () async {
    final seq = _sequence([Exception('offline'), OrderStatus.confirmed]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast);

    expect(result!.status, OrderStatus.confirmed);
    expect(seq.calls(), 2);
  });

  test('returns null when every read fails', () async {
    final seq = _sequence([Exception('offline')]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast, maxAttempts: 3);

    expect(result, isNull);
    expect(seq.calls(), 3);
  });

  test('a cancelled order counts as settled', () async {
    final seq = _sequence([OrderStatus.awaitingPayment, OrderStatus.cancelled]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast);

    expect(result!.status, OrderStatus.cancelled);
  });

  test('reports every order it reads through onUpdate', () async {
    final seq = _sequence([OrderStatus.awaitingPayment, OrderStatus.pending]);
    final seen = <OrderStatus>[];

    await pollUntilPaid(fetch: seq.fetch, interval: _fast, onUpdate: (o) => seen.add(o.status));

    expect(seen, [OrderStatus.awaitingPayment, OrderStatus.pending]);
  });

  test('stops as soon as isCancelled turns true', () async {
    final seq = _sequence([OrderStatus.awaitingPayment]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast, maxAttempts: 10, isCancelled: () => seq.calls() >= 2);

    expect(seq.calls(), 2);
    expect(result!.status, OrderStatus.awaitingPayment);
  });

  test('never reads anything if it was cancelled before it started', () async {
    final seq = _sequence([OrderStatus.awaitingPayment]);

    final result = await pollUntilPaid(fetch: seq.fetch, interval: _fast, isCancelled: () => true);

    expect(seq.calls(), 0);
    expect(result, isNull);
  });

  test('a read that finishes after cancellation is discarded', () async {
    var cancelled = false;
    var updates = 0;
    final result = await pollUntilPaid(
      fetch: () async {
        cancelled = true; // the screen was closed while this request was in flight
        return _order(OrderStatus.pending);
      },
      interval: _fast,
      isCancelled: () => cancelled,
      onUpdate: (_) => updates++,
    );

    expect(updates, 0);
    expect(result, isNull);
  });
}
