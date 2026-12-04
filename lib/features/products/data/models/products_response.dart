import '../../domain/entities/product.dart';

class ProductsResponse {
  const ProductsResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<Product> data;
  final bool hasNextPage;
  final int totalCount;
}
