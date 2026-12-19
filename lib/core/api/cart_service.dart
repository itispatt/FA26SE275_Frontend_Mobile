import 'package:dio/dio.dart';

import '../../features/cart/domain/entities/cart.dart';
import '../../features/products/domain/entities/product.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';

/// A line of the server cart: its ids plus the ready-to-show [item].
typedef RemoteCartLine = ({String itemId, String uomId, CartItem item});

/// `CartController` (`/api/v1/carts`). Every call returns the whole cart.
class CartService {
  CartService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  static const _items = '${ApiConstants.carts}/items';

  Future<List<RemoteCartLine>> fetch() async => _parse(await _dio.get<Map<String, dynamic>>(ApiConstants.carts));

  /// Adds [quantity] on top of any line the cart already has for this unit.
  Future<List<RemoteCartLine>> add({required String productId, required String uomId, required int quantity}) async =>
      _parse(
        await _dio.post<Map<String, dynamic>>(
          _items,
          data: {'productId': productId, 'uomId': uomId, 'quantity': quantity},
        ),
      );

  Future<List<RemoteCartLine>> update(String itemId, int quantity) async =>
      _parse(await _dio.patch<Map<String, dynamic>>('$_items/$itemId', data: {'quantity': quantity}));

  /// Deletes several lines at once. The backend empties the **whole** cart on
  /// an empty list, so that case never reaches it.
  Future<List<RemoteCartLine>> removeMany(List<String> itemIds) async {
    if (itemIds.isEmpty) return fetch();
    return _parse(await _dio.delete<Map<String, dynamic>>(_items, data: {'itemIds': itemIds}));
  }

  List<RemoteCartLine> _parse(Response<Map<String, dynamic>> res) {
    final data = res.data!['data'] as Map<String, dynamic>;
    return [for (final e in (data['items'] as List? ?? const []).cast<Map<String, dynamic>>()) parseLine(e)];
  }

  /// `CartItemResponse` -> a [CartItem] carrying just enough of its product.
  /// `availableQuantity` is already counted in this unit, hence the unit's
  /// default conversion factor of 1.
  static RemoteCartLine parseLine(Map<String, dynamic> json) {
    final uomId = json['uomId'] as String;
    final price = (json['unitPrice'] as num?)?.toDouble() ?? 0;
    final available = (json['availableQuantity'] as num?)?.floor() ?? 0;
    final quantity = (json['quantity'] as num).toDouble();
    final unit = ProductUnit(
      id: uomId,
      name: json['unitName'] as String? ?? '',
      price: price,
      listPrice: (json['originalUnitPrice'] as num?)?.toDouble(),
      isDefault: true,
      weightGram: (json['weightGram'] as num?)?.toDouble(),
      expiryDiscountQuantity: (json['expiryDiscountQuantity'] as num?)?.floor() ?? 0,
      expiryDiscountPrice: (json['expiryDiscountUnitPrice'] as num?)?.toDouble(),
    );
    final product = Product(
      id: json['productId'] as String,
      name: json['productName'] as String? ?? '',
      price: price,
      stock: available,
      imageUrl: json['imgUrl'] as String?,
      brand: json['brand'] as String? ?? '',
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
      units: [unit],
    );
    return (
      itemId: json['id'] as String,
      uomId: uomId,
      item: CartItem(
        product: product,
        unit: unit,
        // The app only sells whole units.
        quantity: quantity < 1 ? 1 : quantity.round(),
        purchasable: json['purchasable'] as bool? ?? true,
        availableQuantity: available,
      ),
    );
  }
}
