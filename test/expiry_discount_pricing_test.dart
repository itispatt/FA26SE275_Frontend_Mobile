import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/cart_service.dart';
import 'package:fa26se275_mobile/features/cart/domain/entities/cart.dart';
import 'package:fa26se275_mobile/features/products/data/models/product_model.dart';

void main() {
  CartItem line({required int quantity, num? expiryQuantity, num? expiryPrice}) => CartService.parseLine({
    'id': 'line-1', 'productId': 'p1', 'productName': 'Bột mì', 'uomId': 'u1', 'unitName': '1kg',
    'unitPrice': 60000, 'originalUnitPrice': 60000, 'quantity': quantity, 'availableQuantity': 10,
    'expiryDiscountQuantity': expiryQuantity, 'expiryDiscountUnitPrice': expiryPrice,
  }).item;

  test('a line without an expiry discount is unitPrice × quantity', () {
    expect(line(quantity: 3).subtotal, 180000);
    expect(line(quantity: 3, expiryQuantity: 0).subtotal, 180000);
    expect(line(quantity: 3).expiryDiscountedQuantity, 0);
  });

  test('a partly discounted line adds both prices', () {
    final item = line(quantity: 3, expiryQuantity: 2, expiryPrice: 35000);
    expect(item.expiryDiscountedQuantity, 2);
    expect(item.subtotal, 130000);
    expect(Cart(items: [item, line(quantity: 1)]).subtotal, 190000);
  });

  test('a fully discounted line only uses the expiry price', () {
    expect(line(quantity: 2, expiryQuantity: 2, expiryPrice: 35000).subtotal, 70000);
  });

  test('changing the quantity keeps the discount on at most that many', () {
    final item = line(quantity: 2, expiryQuantity: 2, expiryPrice: 35000);
    expect(item.copyWith(quantity: 1).subtotal, 35000);
    expect(item.copyWith(quantity: 3).subtotal, 130000);
  });

  test('a buy-now line is priced from the product response', () {
    final product = ProductModel.fromJson({
      'productId': 'p1', 'name': 'Bột mì', 'saleableQuantity': 10, 'discountPercent': 10,
      'units': [
        {
          'unitId': 'u1', 'unitName': '1kg', 'base': true, 'sellingPrice': 60000,
          'expiryDiscountQuantity': 2, 'expiryDiscountUnitPrice': 35000,
        },
      ],
    }).toEntity();
    final item = CartItem(product: product, quantity: 3, unit: product.units.single);
    expect(item.subtotal, 2 * 35000 + 54000);
  });
}
