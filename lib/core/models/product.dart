enum ProductCategory { flour, sugar, dairy, equipment, decoration, other }

ProductCategory _categoryFromJson(String? value) {
  return ProductCategory.values.firstWhere((c) => c.name == value, orElse: () => ProductCategory.other);
}

/// A sellable unit/variant of a [Product] (e.g. "1kg bag" vs "25kg sack"),
/// each with its own price.
class ProductUnit {
  const ProductUnit({required this.id, required this.name, required this.price, this.isDefault = false});

  final String id;
  final String name;
  final double price;
  final bool isDefault;

  factory ProductUnit.fromJson(Map<String, dynamic> json) {
    return ProductUnit(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'price': price, 'isDefault': isDefault};
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.imageUrl,
    this.category = ProductCategory.other,
    this.description = '',
    this.brand = '',
    this.storageGuide,
    this.units = const [],
  });

  final String id;
  final String name;
  final double price;
  final int stock;
  final String? imageUrl;
  final ProductCategory category;
  final String description;
  final String brand;
  final String? storageGuide;
  /// Alternate sellable units (e.g. bag vs sack). Empty when the product is
  /// only sold in its base unit at [price].
  final List<ProductUnit> units;

  bool get inStock => stock > 0;

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      imageUrl: json['imageUrl'] as String?,
      category: _categoryFromJson(json['category'] as String?),
      description: json['description'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      storageGuide: json['storageGuide'] as String?,
      units: (json['units'] as List? ?? const []).map((e) => ProductUnit.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'stock': stock,
        'imageUrl': imageUrl,
        'category': category.name,
        'description': description,
        'brand': brand,
        'storageGuide': storageGuide,
        'units': units.map((e) => e.toJson()).toList(),
      };
}
