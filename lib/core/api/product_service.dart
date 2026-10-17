import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/products/domain/entities/product.dart';
import '../../features/products/data/models/product_model.dart';
import '../../features/products/data/models/products_response.dart';

/// Class-based service for the product catalog, calling the real backend
/// (`/api/products`, `/api/product-categories` — see `API_REFERENCE.md`
/// anomaly 1 for why neither has the usual `/v1` segment).
class ProductService {
  ProductService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  /// Largest `size` the backend accepts — `ProductServiceImpl.list` throws
  /// `400 Bad Request` ("Page must be non-negative and page size cannot
  /// exceed 100") above this, so a full catalog needs multiple page fetches
  /// rather than one oversized one.
  static const _maxPageSize = 100;

  /// The backend's `GET /api/products` list endpoint has no free-text
  /// `search` query param (only `categoryId`/`brand`/`Pageable`), so a text
  /// [search] is applied client-side over the full catalog, mirroring the
  /// web app's approach until the backend grows a real search param.
  Future<ProductsResponse> getAll({String? search, String? categoryId}) async {
    try {
      final content = <Map<String, dynamic>>[];
      var page = 0;
      var totalPages = 1;
      do {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiConstants.products,
          queryParameters: {if (categoryId != null) 'categoryId': categoryId, 'page': page, 'size': _maxPageSize},
        );
        final data = res.data!['data'] as Map<String, dynamic>;
        content.addAll((data['content'] as List).cast<Map<String, dynamic>>());
        totalPages = data['totalPages'] as int? ?? 1;
        page++;
      } while (page < totalPages);

      final categories = await getCategories();
      final categoryNames = {for (final c in categories) c.id: c.name};
      var results = content
          .map((e) => ProductModel.fromJson(e, categoryName: categoryNames[e['categoryId']]).toEntity())
          .toList();
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim().toLowerCase();
        results = results.where((p) => p.name.toLowerCase().contains(query)).toList();
      }
      return ProductsResponse(data: results, hasNextPage: false, totalCount: results.length);
    } catch (e) {
      throw Exception('Failed to load products: $e');
    }
  }

  Future<Product> getById(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.products}/$id');
      final data = res.data!['data'] as Map<String, dynamic>;
      final categories = await getCategories();
      final categoryName = categories.firstWhere(
        (c) => c.id == data['categoryId'],
        orElse: () => const ProductCategoryOption(id: '', name: ''),
      ).name;
      return ProductModel.fromJson(data, categoryName: categoryName.isEmpty ? null : categoryName).toEntity();
    } catch (e) {
      throw Exception('Failed to load product: $e');
    }
  }

  Future<List<ProductCategoryOption>> getCategories() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiConstants.productCategories);
      final list = res.data!['data'] as List;
      return list
          .map(
            (e) => ProductCategoryOption(
              id: (e as Map<String, dynamic>)['productCategoryId'] as String,
              name: e['categoryName'] as String,
            ),
          )
          .toList();
    } catch (e) {
      throw Exception('Failed to load product categories: $e');
    }
  }
}
