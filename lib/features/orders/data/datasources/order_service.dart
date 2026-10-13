import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../../products/data/datasources/product_service.dart';
import '../../../products/data/models/product_model.dart';
import '../../../products/domain/entities/product.dart';
import '../../domain/entities/order.dart';
import '../models/create_order_dto.dart';
import '../models/order_model.dart';
import '../models/orders_response.dart';

/// Class-based service for orders. Mock-backed until a real backend exists —
/// `create` depends on [ProductService] to resolve each line item's product
/// (the same cross-feature composition the presentation layer already used
/// via `CartScope`/`ProductService`, just moved into the service layer).
class OrderService {
  OrderService({ProductService? productService})
    : _dio = DioClient.instance.dio,
      _productService = productService ?? ProductService();

  // ignore: unused_field
  final Dio _dio;
  final ProductService _productService;

  late final List<OrderModel> _orders = [
    OrderModel(
      id: 'ORD-1001',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      status: OrderStatus.shipping,
      total: 185000,
      shippingAddress: '123 Nguyen Trai, Hanoi',
      note: 'Please deliver during office hours.',
      shipment: const ShipmentInfoModel(provider: 'GoShip', trackingCode: 'GOSHIP2026100512345'),
      payment: const PaymentInfoModel(method: 'Cash on delivery', status: 'Pending'),
      items: const [
        OrderItemModel(
          product: ProductModel(id: 'p1', name: 'Bread Flour 1kg', price: 45000, stock: 120, category: ProductCategory.flour),
          quantity: 2,
          unitPrice: 45000,
        ),
        OrderItemModel(
          product: ProductModel(id: 'p3', name: 'Caster Sugar 1kg', price: 32000, stock: 150, category: ProductCategory.sugar),
          quantity: 1,
          unitPrice: 32000,
        ),
      ],
    ),
    OrderModel(
      id: 'ORD-1000',
      createdAt: DateTime.now().subtract(const Duration(days: 6)),
      status: OrderStatus.completed,
      total: 95000,
      shippingAddress: '123 Nguyen Trai, Hanoi',
      shipment: const ShipmentInfoModel(provider: 'GoShip', trackingCode: 'GOSHIP2026092012001'),
      payment: const PaymentInfoModel(method: 'Bank transfer', status: 'Paid'),
      items: const [
        OrderItemModel(
          product: ProductModel(id: 'p4', name: 'Unsalted Butter 500g', price: 95000, stock: 60, category: ProductCategory.dairy),
          quantity: 1,
          unitPrice: 95000,
        ),
      ],
    ),
  ];
  int _nextOrderNumber = 1002;

  Future<OrdersResponse> getAll({OrderStatus? status}) async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.orders, queryParameters: {'status': status?.name});`
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final results = _orders.where((o) => status == null || o.status == status).toList();
      final data = results.map((m) => m.toEntity()).toList();
      return OrdersResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Failed to load orders: $e');
    }
  }

  Future<Order> getById(String id) async {
    try {
      // TODO: replace with `final res = await _dio.get('${ApiConstants.orders}/$id');`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final model = _orders.firstWhere((o) => o.id == id, orElse: () => throw Exception('Order $id not found'));
      return model.toEntity();
    } catch (e) {
      throw Exception('Failed to load order: $e');
    }
  }

  Future<Order> create(CreateOrderDTO dto) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.orders, data: dto.toJson());`
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final items = <OrderItemModel>[];
      for (final item in dto.items) {
        final product = await _productService.getById(item.productId);
        items.add(
          OrderItemModel(
            product: ProductModel.fromEntity(product),
            quantity: item.quantity,
            unitPrice: item.unitPrice,
          ),
        );
      }
      final total = items.fold<double>(0, (sum, item) => sum + item.quantity * item.unitPrice);
      final model = OrderModel(
        id: 'ORD-${_nextOrderNumber++}',
        createdAt: DateTime.now(),
        status: OrderStatus.pending,
        items: items,
        total: total,
        shippingAddress: dto.shippingAddress,
        note: dto.note,
        payment: PaymentInfoModel(method: dto.paymentMethod, status: 'Pending'),
      );
      _orders.insert(0, model);
      return model.toEntity();
    } catch (e) {
      throw Exception('Failed to create order: $e');
    }
  }

  Future<Order> cancel(String id) async {
    try {
      // TODO: replace with `await _dio.post('${ApiConstants.orders}/$id/cancel');`
      return _setStatus(id, OrderStatus.cancelled);
    } catch (e) {
      throw Exception('Failed to cancel order: $e');
    }
  }

  Future<Order> confirmReceived(String id) async {
    try {
      // TODO: replace with `await _dio.post('${ApiConstants.orders}/$id/confirm-received');`
      return _setStatus(id, OrderStatus.completed);
    } catch (e) {
      throw Exception('Failed to confirm order: $e');
    }
  }

  Future<Order> _setStatus(String id, OrderStatus status) async {
    final index = _orders.indexWhere((o) => o.id == id);
    if (index == -1) throw Exception('Order $id not found');
    final updated = _orders[index].copyWith(status: status);
    _orders[index] = updated;
    return updated.toEntity();
  }
}
