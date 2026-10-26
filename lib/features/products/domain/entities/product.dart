/// A product category as returned by `GET /api/product-categories` — a
/// flat, backend-managed list (not a fixed client-side enum), fetched once
/// and attached to each [Product] by id. Never independently paginated from
/// a product's point of view, so it stays a bare class rather than its own
/// entity/model split.
class ProductCategoryOption {
  const ProductCategoryOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// Alternate sellable unit/variant of a [Product] (e.g. "1kg bag" vs "25kg
/// sack"), each with its own price — never fetched independently of its
/// parent product, so it stays a bare class here rather than a separate DTO.
class ProductUnit {
  const ProductUnit({
    required this.id,
    required this.name,
    required this.price,
    this.isDefault = false,
    this.isSale = false,
    this.weightGram,
  });

  final String id;
  final String name;
  final double price;
  final bool isDefault;
  final bool isSale;
  final double? weightGram;

  factory ProductUnit.fromJson(Map<String, dynamic> json) {
    return ProductUnit(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      isDefault: json['isDefault'] as bool? ?? false,
      isSale: json['isSale'] as bool? ?? false,
      weightGram: (json['weightGram'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'isDefault': isDefault,
    'isSale': isSale,
    'weightGram': weightGram,
  };
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.imageUrl,
    this.categoryId,
    this.categoryName,
    this.description = '',
    this.brand = '',
    this.storageGuide,
    this.units = const [],
    this.discountPercent = 0,
    this.minStock = 0,
    this.sku = '',
  });

  final String id;
  final String name;
  final double price;
  final int stock;
  final String? imageUrl;
  final String? categoryId;
  final String? categoryName;
  final String description;
  final String brand;
  final String? storageGuide;
  final List<ProductUnit> units;
  final double discountPercent;
  final int minStock;
  final String sku;

  bool get inStock => stock > 0;

  /// The unit shown on the product card / used by default at checkout:
  /// the one flagged both `base` and `sale` on the backend, falling back to
  /// the plain base unit, then the first unit.
  ProductUnit? get defaultUnit {
    if (units.isEmpty) return null;
    for (final unit in units) {
      if (unit.isDefault && unit.isSale) return unit;
    }
    return units.firstWhere((u) => u.isDefault, orElse: () => units.first);
  }
}
