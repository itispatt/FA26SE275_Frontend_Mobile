enum ProductCategory { flour, sugar, dairy, equipment, decoration, other }

ProductCategory _categoryFromJson(String? value) {
  return ProductCategory.values.firstWhere((c) => c.name == value, orElse: () => ProductCategory.other);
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
  });

  final String id;
  final String name;
  final double price;
  final int stock;
  final String? imageUrl;
  final ProductCategory category;
  final String description;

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
      };
}
