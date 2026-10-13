import '../../domain/entities/product.dart';

ProductCategory _categoryFromJson(String? value) {
  return ProductCategory.values.firstWhere((c) => c.name == value, orElse: () => ProductCategory.other);
}

class ProductModel {
  const ProductModel({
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

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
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

  factory ProductModel.fromEntity(Product product) {
    return ProductModel(
      id: product.id,
      name: product.name,
      price: product.price,
      stock: product.stock,
      imageUrl: product.imageUrl,
      category: product.category,
      description: product.description,
      brand: product.brand,
      storageGuide: product.storageGuide,
      units: product.units,
    );
  }

  Product toEntity() {
    return Product(
      id: id,
      name: name,
      price: price,
      stock: stock,
      imageUrl: imageUrl,
      category: category,
      description: description,
      brand: brand,
      storageGuide: storageGuide,
      units: units,
    );
  }
}
