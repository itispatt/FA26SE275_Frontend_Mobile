import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/products/domain/entities/product.dart';
import '../../features/products/data/models/product_model.dart';
import '../../features/products/data/models/products_response.dart';

/// Class-based service for the product catalog, calling the real backend
/// (`/api/products`, `/api/product-categories` — see `API_REFERENCE.md`
/// anomaly 1 for why neither has the usual `/v1` segment).
///
/// Singleton (mirrors [DioClient]/`RecipeService`) so [getCategories]'s
/// cache is actually shared — every screen does `ProductService()`
/// expecting one instance, and categories are global reference data that
/// never need refetching mid-session.
class ProductService {
  factory ProductService() => instance;

  ProductService._internal() : _dio = DioClient.instance.dio;

  static final ProductService instance = ProductService._internal();

  final Dio _dio;

  /// Single-flight cache for [getCategories] — set to null on failure so a
  /// later call can retry instead of being stuck re-throwing forever.
  Future<List<ProductCategoryOption>>? _categoriesFuture;

  String _detail(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] is String) return data['message'] as String;
    }
    return e.toString();
  }

  /// Largest `size` the backend accepts — `ProductServiceImpl.list` throws
  /// `400 Bad Request` ("Page must be non-negative and page size cannot
  /// exceed 100") above this, so a full catalog needs multiple page fetches
  /// rather than one oversized one.
  static const _maxPageSize = 100;

  /// Loads the full catalog. A text [search] is applied client-side
  /// (accent-insensitive matching happens in the screens). The backend does
  /// accept `name`/`keyword` params, but every caller currently needs the
  /// whole list anyway.
  ///
  /// [inStockOnly] (default) sends `status=ACTIVE`: the backend computes that
  /// status from current stock, so it means "can be bought right now". Pass
  /// `false` to also get out-of-stock (`INACTIVE`) products — the backend
  /// then applies no status filter at all, so `DISCONTINUE` products come
  /// back too and the caller must drop them.
  Future<ProductsResponse> getAll({String? search, String? categoryId, bool inStockOnly = true}) async {
    try {
      // Fetched alongside the product pages below rather than after them —
      // it's an independent request, so there's no reason to pay for it
      // serially on every call.
      final categoriesFuture = getCategories();

      final content = <Map<String, dynamic>>[];
      var page = 0;
      var totalPages = 1;
      do {
        final res = await _dio.get<Map<String, dynamic>>(
          ApiConstants.products,
          queryParameters: {
            if (categoryId != null) 'categoryId': categoryId,
            if (inStockOnly) 'status': 'ACTIVE',
            'page': page,
            'size': _maxPageSize,
          },
        );
        final data = res.data!['data'] as Map<String, dynamic>;
        content.addAll((data['content'] as List).cast<Map<String, dynamic>>());
        totalPages = data['totalPages'] as int? ?? 1;
        page++;
      } while (page < totalPages);

      final categories = await categoriesFuture;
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
      throw Exception('Không thể tải sản phẩm: ${_detail(e)}');
    }
  }

  /// Newest purchasable products (`status=ACTIVE`, `createdAt` desc) for the
  /// home screen — one small request instead of paging the whole catalog.
  Future<List<Product>> getNewest({int size = 3}) async {
    try {
      final categoriesFuture = getCategories();
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.products,
        queryParameters: {'status': 'ACTIVE', 'page': 0, 'size': size, 'sort': 'createdAt,desc'},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final categoryNames = {for (final c in await categoriesFuture) c.id: c.name};
      return (data['content'] as List)
          .cast<Map<String, dynamic>>()
          .map((e) => ProductModel.fromJson(e, categoryName: categoryNames[e['categoryId']]).toEntity())
          .toList();
    } catch (e) {
      throw Exception('Không thể tải sản phẩm: ${_detail(e)}');
    }
  }

  Future<Product> getById(String id) async {
    try {
      final detailFuture = _dio.get<Map<String, dynamic>>('${ApiConstants.products}/$id');
      final categoriesFuture = getCategories();
      final res = await detailFuture;
      final data = res.data!['data'] as Map<String, dynamic>;
      final categories = await categoriesFuture;
      final categoryName = categories
          .firstWhere(
            (c) => c.id == data['categoryId'],
            orElse: () => const ProductCategoryOption(id: '', name: ''),
          )
          .name;
      return ProductModel.fromJson(data, categoryName: categoryName.isEmpty ? null : categoryName).toEntity();
    } catch (e) {
      throw Exception('Không thể tải sản phẩm: ${_detail(e)}');
    }
  }

  Future<List<ProductCategoryOption>> getCategories() {
    return _categoriesFuture ??= _fetchCategories();
  }

  Future<List<ProductCategoryOption>> _fetchCategories() async {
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
      _categoriesFuture = null;
      throw Exception('Không thể tải danh mục sản phẩm: ${_detail(e)}');
    }
  }
}
