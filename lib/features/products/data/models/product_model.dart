import '../../domain/entities/product.dart';

/// Maps a backend `ProductUnitResponse{unitId, unitName, conversionFactor,
/// base, sale, sellingPrice, status, weightGram}` onto the entity's
/// [ProductUnit] shape.
///
/// `sellingPrice` is the price **before** the product's `discountPercent`:
/// the backend applies the discount only when an order is created
/// (`unitPrice = sellingPrice * (100 - discount) / 100`, rounded half-up to a
/// whole đồng). It is mirrored here so every screen shows the same price the
/// customer will actually be charged, keeping the raw value in
/// [ProductUnit.listPrice] for the strikethrough.
ProductUnit _unitFromJson(Map<String, dynamic> json, {required double discountPercent}) {
  final sellingPrice = (json['sellingPrice'] as num?)?.toDouble() ?? 0;
  return ProductUnit(
    id: json['unitId'] as String? ?? '',
    name: json['unitName'] as String? ?? '',
    price: _applyDiscount(sellingPrice, discountPercent),
    listPrice: sellingPrice,
    isDefault: json['base'] as bool? ?? false,
    isSale: json['sale'] as bool? ?? true,
    weightGram: (json['weightGram'] as num?)?.toDouble(),
    conversionFactor: (json['conversionFactor'] as num?)?.toDouble() ?? 1,
    status: json['status'] as String? ?? 'ACTIVE',
    expiryDiscountQuantity: (json['expiryDiscountQuantity'] as num?)?.floor() ?? 0,
    expiryDiscountPrice: (json['expiryDiscountUnitPrice'] as num?)?.toDouble(),
  );
}

/// Same arithmetic as the backend's `resolveUnitPrice` (round half-up to 0
/// decimals). The epsilon only guards against double error landing a true
/// `.5` just below the boundary.
double _applyDiscount(double sellingPrice, double discountPercent) {
  if (discountPercent <= 0) return sellingPrice;
  return (sellingPrice * (100 - discountPercent) / 100 + 1e-9).roundToDouble();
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
    this.status = ProductStatus.active,
    this.nearestExpiryDate,
    this.wholesaleTiers = const [],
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
  final String status;
  final DateTime? nearestExpiryDate;
  final List<WholesaleTier> wholesaleTiers;

  /// Backend `ProductResponse` has no top-level `price` — it only exists per
  /// unit — so [price] is derived here as the base unit's discounted price
  /// (falling back to the first active unit, then the first unit, or 0 for a
  /// unit-less product).
  ///
  /// [stock] is the backend's `saleableQuantity` (lots that haven't expired),
  /// not `stockQuantity`; the latter is only a fallback for a response that
  /// lacks it.
  factory ProductModel.fromJson(Map<String, dynamic> json, {String? categoryName}) {
    final discountPercent = (json['discountPercent'] as num?)?.toDouble() ?? 0;
    final units = (json['units'] as List? ?? const [])
        .map((e) => _unitFromJson(e as Map<String, dynamic>, discountPercent: discountPercent))
        .toList();
    final activeUnits = units.where((u) => u.isActive).toList();
    final pool = activeUnits.isEmpty ? units : activeUnits;
    final baseUnit = pool.isEmpty ? null : pool.firstWhere((u) => u.isDefault, orElse: () => pool.first);
    final saleable = (json['saleableQuantity'] as num?) ?? (json['stockQuantity'] as num?);
    return ProductModel(
      id: json['productId'] as String,
      name: json['name'] as String,
      price: baseUnit?.price ?? 0,
      stock: saleable?.floor() ?? 0,
      imageUrl: json['imgUrl'] as String?,
      categoryId: json['categoryId'] as String?,
      categoryName: categoryName,
      description: json['description'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      storageGuide: json['storageGuide'] as String?,
      units: units,
      discountPercent: discountPercent,
      minStock: (json['minStock'] as num?)?.toInt() ?? 0,
      sku: json['sku'] as String? ?? '',
      status: json['status'] as String? ?? ProductStatus.active,
      nearestExpiryDate: DateTime.tryParse(json['nearestSaleableExpiryDate'] as String? ?? ''),
      wholesaleTiers: [
        for (final e in (json['wholesaleDiscountTiers'] as List? ?? const []).cast<Map<String, dynamic>>())
          WholesaleTier(
            minBaseQuantity: (e['minBaseQuantity'] as num).toDouble(),
            discountPercent: (e['discountPercent'] as num).toDouble(),
          ),
      ],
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
    'status': status,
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
      status: product.status,
      nearestExpiryDate: product.nearestExpiryDate,
      wholesaleTiers: product.wholesaleTiers,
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
      status: status,
      nearestExpiryDate: nearestExpiryDate,
      wholesaleTiers: wholesaleTiers,
    );
  }
}
