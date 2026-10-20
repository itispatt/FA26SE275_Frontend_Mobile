import '../../domain/entities/product.dart';

/// Maps a backend `ProductUnitResponse{unitId, unitName, conversionFactor,
/// base, sale, sellingPrice, status, weightGram}` onto the entity's
/// [ProductUnit] shape — only the fields the presentation layer actually
/// uses (`conversionFactor`/`weightGram`/`status` aren't shown anywhere yet).
ProductUnit _unitFromJson(Map<String, dynamic> json) {
  return ProductUnit(
    id: json['unitId'] as String? ?? '',
    name: json['unitName'] as String? ?? '',
    price: (json['sellingPrice'] as num?)?.toDouble() ?? 0,
    isDefault: json['base'] as bool? ?? false,
    isSale: json['sale'] as bool? ?? false,
    weightGram: (json['weightGram'] as num?)?.toDouble(),
  );
}

class ProductModel {
  const ProductModel({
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

  /// Backend `ProductResponse` has no top-level `price` — it only exists per
  /// unit — so [price] is derived here as the base unit's `sellingPrice`
  /// (falling back to the first unit, or 0 for a unit-less product).
  factory ProductModel.fromJson(Map<String, dynamic> json, {String? categoryName}) {
    final units = (json['units'] as List? ?? const []).map((e) => _unitFromJson(e as Map<String, dynamic>)).toList();
    final baseUnit = units.isEmpty ? null : units.firstWhere((u) => u.isDefault, orElse: () => units.first);
    return ProductModel(
      id: json['productId'] as String,
      name: json['name'] as String,
      price: baseUnit?.price ?? 0,
      stock: (json['stockQuantity'] as num?)?.toInt() ?? 0,
      imageUrl: json['imgUrl'] as String?,
      categoryId: json['categoryId'] as String?,
      categoryName: categoryName,
      description: json['description'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      storageGuide: json['storageGuide'] as String?,
      units: units,
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
      minStock: (json['minStock'] as num?)?.toInt() ?? 0,
      sku: json['sku'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'productId': id,
    'name': name,
    'stockQuantity': stock,
    'imgUrl': imageUrl,
    'categoryId': categoryId,
    'description': description,
    'brand': brand,
    'storageGuide': storageGuide,
    'units': units.map((e) => e.toJson()).toList(),
    'discountPercent': discountPercent,
    'minStock': minStock,
    'sku': sku,
  };

  factory ProductModel.fromEntity(Product product) {
    return ProductModel(
      id: product.id,
      name: product.name,
      price: product.price,
      stock: product.stock,
      imageUrl: product.imageUrl,
      categoryId: product.categoryId,
      categoryName: product.categoryName,
      description: product.description,
      brand: product.brand,
      storageGuide: product.storageGuide,
      units: product.units,
      discountPercent: product.discountPercent,
      minStock: product.minStock,
      sku: product.sku,
    );
  }

  Product toEntity() {
    return Product(
      id: id,
      name: name,
      price: price,
      stock: stock,
      imageUrl: imageUrl,
      categoryId: categoryId,
      categoryName: categoryName,
      description: description,
      brand: brand,
      storageGuide: storageGuide,
      units: units,
      discountPercent: discountPercent,
      minStock: minStock,
      sku: sku,
    );
  }
}
