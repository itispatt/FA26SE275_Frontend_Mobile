import 'order.dart';

/// Backend `OrderHistoryAction`.
enum OrderHistoryAction { created, statusChanged, cancelled, receivedConfirmed, unknown }

/// Backend `OrderActorType`: who caused the entry.
enum OrderActor { customer, staff, system, unknown }

/// One row of `GET /api/v1/orders/{id}/history` (`OrderHistoryResponse`),
/// oldest first.
class OrderHistoryEntry {
  const OrderHistoryEntry({
    required this.action,
    required this.actor,
    required this.createdAt,
    this.fromStatus,
    this.toStatus,
    this.note,
  });

  final OrderHistoryAction action;
  final OrderActor actor;
  final DateTime createdAt;
  final OrderStatus? fromStatus;

  /// Not meaningful for [OrderHistoryAction.receivedConfirmed]: the backend
  /// records `CONFIRMED` there although the order stays `DELIVERED`
  /// (`OrderServiceImpl.confirmReceived`), so the UI must not read it.
  final OrderStatus? toStatus;
  final String? note;
}
