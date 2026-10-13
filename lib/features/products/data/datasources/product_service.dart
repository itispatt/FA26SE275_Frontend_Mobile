import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/product.dart';
import '../models/product_model.dart';
import '../models/products_response.dart';

/// Class-based service for the product catalog. Mock-backed until a real
/// backend exists — each method has a `// TODO` marking the real Dio call.
class ProductService {
  ProductService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;

  final List<ProductModel> _products = const [
    ProductModel(
      id: 'p1',
      name: 'Bread Flour 1kg',
      price: 45000,
      stock: 120,
      category: ProductCategory.flour,
      description: 'High-protein (13%) flour for chewy, open-crumb loaves with a crisp crust.',
      brand: 'Vinh Phat',
      storageGuide: 'Store in a cool, dry place away from moisture. Best used within 12 months.',
      units: [
        ProductUnit(id: 'u1', name: '1kg bag', price: 45000, isDefault: true),
        ProductUnit(id: 'u2', name: '25kg sack', price: 1050000),
      ],
    ),
    ProductModel(id: 'p2', name: 'Cake Flour 1kg', price: 48000, stock: 80, category: ProductCategory.flour),
    ProductModel(id: 'p3', name: 'Caster Sugar 1kg', price: 32000, stock: 150, category: ProductCategory.sugar),
    ProductModel(id: 'p4', name: 'Unsalted Butter 500g', price: 95000, stock: 60, category: ProductCategory.dairy),
    ProductModel(id: 'p5', name: 'Stand Mixer', price: 3200000, stock: 5, category: ProductCategory.equipment),
    ProductModel(id: 'p6', name: 'Piping Tip Set', price: 120000, stock: 0, category: ProductCategory.decoration),
  ];

  Future<ProductsResponse> getAll({String? search, ProductCategory? category}) async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.products, queryParameters: {'search': search, 'category': category?.name});`
      await Future<void>.delayed(const Duration(milliseconds: 300));
      var results = _products.toList();
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim().toLowerCase();
        results = results.where((p) => p.name.toLowerCase().contains(query)).toList();
      }
      if (category != null) {
        results = results.where((p) => p.category == category).toList();
      }
      final data = results.map((m) => m.toEntity()).toList();
      return ProductsResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Failed to load products: $e');
    }
  }

  Future<Product> getById(String id) async {
    try {
      // TODO: replace with `final res = await _dio.get('${ApiConstants.products}/$id');`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final model = _products.firstWhere((p) => p.id == id, orElse: () => throw Exception('Product $id not found'));
      return model.toEntity();
    } catch (e) {
      throw Exception('Failed to load product: $e');
    }
  }
}
