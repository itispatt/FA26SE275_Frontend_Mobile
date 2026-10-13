import '../../domain/entities/order.dart';

class OrdersResponse {
  const OrdersResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<Order> data;
  final bool hasNextPage;
  final int totalCount;
}
