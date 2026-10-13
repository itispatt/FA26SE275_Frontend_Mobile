enum ProductCategory { flour, sugar, dairy, equipment, decoration, other }

/// Alternate sellable unit/variant of a [Product] (e.g. "1kg bag" vs "25kg
/// sack"), each with its own price — never fetched independently of its
/// parent product, so it stays a bare class here rather than a separate DTO.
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
  final List<ProductUnit> units;

  bool get inStock => stock > 0;
}
