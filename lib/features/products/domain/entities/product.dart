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

/// Backend `ProductStatus` as seen by the customer app. `status` is a
/// *computed* value on the backend (only `DISCONTINUE` is stored):
/// `ACTIVE` = at least one unit is currently sellable, `INACTIVE` = out of
/// stock or not fully configured, `DISCONTINUE` = soft-deleted.
class ProductStatus {
  ProductStatus._();

  static const active = 'ACTIVE';
  static const inactive = 'INACTIVE';
  static const discontinue = 'DISCONTINUE';
}

/// Alternate sellable unit/variant of a [Product] (e.g. "1kg bag" vs "25kg
/// sack"), each with its own price — never fetched independently of its
/// parent product, so it stays a bare class here rather than a separate DTO.
class ProductUnit {
  const ProductUnit({
    required this.id,
    required this.name,
    required this.price,
    this.listPrice,
    this.isDefault = false,
    this.isSale = true,
    this.weightGram,
    this.conversionFactor = 1,
    this.status = 'ACTIVE',
    this.expiryDiscountQuantity = 0,
    this.expiryDiscountPrice,
  });

  final String id;
  final String name;

  /// What the customer actually pays per unit — the backend's
  /// `sellingPrice` with the product's `discountPercent` already applied
  /// (the backend only applies the discount when an order is created, so
  /// the client mirrors it in `ProductModel`). Everything that shows or sums
  /// a price should read this.
  final double price;

  /// The backend's `sellingPrice` as returned — i.e. the price *before* the
  /// product discount. `null` when the unit wasn't built from a backend
  /// response, in which case there is no discount to show.
  final double? listPrice;
  final bool isDefault;

  /// Whether this unit is offered for sale (backend `sale`). Non-sale units
  /// exist for internal bookkeeping and must never be shown to a customer.
  final bool isSale;
  final double? weightGram;

  /// How many base units one of this unit contains (backend
  /// `conversionFactor`; the base unit is 1). Stock is tracked in base
  /// units, so a unit is only buyable while `saleableQuantity >=
  /// conversionFactor`.
  final double conversionFactor;

  /// `ACTIVE` or `INACTIVE`. The backend keeps returning units that were
  /// removed from the product as `INACTIVE`, so they must be filtered out.
  final String status;

  /// How many of this unit are sold at [expiryDiscountPrice] because they
  /// expire soon; the rest cost [price]. On a cart line the backend caps it at
  /// the line's quantity.
  final int expiryDiscountQuantity;

  /// `null` when no unit is discounted for its expiry date.
  final double? expiryDiscountPrice;

  bool get isActive => status == 'ACTIVE';

  bool get hasExpiryDiscount => expiryDiscountQuantity > 0 && expiryDiscountPrice != null;

  /// Out of [quantity], how many get [expiryDiscountPrice].
  int discountedQuantity(int quantity) =>
      expiryDiscountPrice == null ? 0 : (expiryDiscountQuantity < quantity ? expiryDiscountQuantity : quantity);

  /// Price of [quantity] of this unit, as the backend's `lineTotal` counts it.
  double totalFor(int quantity) {
    final discounted = discountedQuantity(quantity);
    return (expiryDiscountPrice ?? 0) * discounted + price * (quantity - discounted);
  }

  /// Weight of one of this unit, e.g. `150g`, `1kg`, `3,6kg` — `null` when the
  /// backend sent none. [weightGram] is grams *per unit*, so it must never be
  /// shown as a bare number next to [name] (that reads as a quantity: "150
  /// Gói", "1000 kg").
  String? get weightLabel {
    final grams = weightGram;
    if (grams == null || grams <= 0) return null;
    if (grams < 1000) return '${grams.round()}g';
    final kg = (grams / 1000 * 100).round() / 100;
    final text = kg == kg.roundToDouble() ? kg.round().toString() : kg.toString().replaceFirst('.', ',');
    return '${text}kg';
  }

  /// Full unit label, e.g. `Gói (150g)`.
  String get label => weightLabel == null ? name : '$name ($weightLabel)';

  /// Pre-discount price for display (strikethrough) — only meaningful when
  /// it differs from [price].
  double get originalPrice => listPrice ?? price;

  factory ProductUnit.fromJson(Map<String, dynamic> json) {
    return ProductUnit(
      id: json['id'] as String,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      listPrice: (json['listPrice'] as num?)?.toDouble(),
      isDefault: json['isDefault'] as bool? ?? false,
      isSale: json['isSale'] as bool? ?? true,
      weightGram: (json['weightGram'] as num?)?.toDouble(),
      conversionFactor: (json['conversionFactor'] as num?)?.toDouble() ?? 1,
      status: json['status'] as String? ?? 'ACTIVE',
      expiryDiscountQuantity: (json['expiryDiscountQuantity'] as num?)?.floor() ?? 0,
      expiryDiscountPrice: (json['expiryDiscountPrice'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'listPrice': listPrice,
    'isDefault': isDefault,
    'isSale': isSale,
    'weightGram': weightGram,
    'conversionFactor': conversionFactor,
    'status': status,
    'expiryDiscountQuantity': expiryDiscountQuantity,
    'expiryDiscountPrice': expiryDiscountPrice,
  };
}

/// Same arithmetic as the backend's `ProductPricing.discountedUnitPrice` (round
/// half-up to a whole đồng). The epsilon only guards against double error
/// landing a true `.5` just below the boundary.
double discountedUnitPrice(double sellingPrice, double discountPercent) {
  if (discountPercent <= 0) return sellingPrice;
  return (sellingPrice * (100 - discountPercent) / 100 + 1e-9).roundToDouble();
}

/// Discount for ordering at least [minBaseQuantity] base units through a
/// wholesale request. Never applies to the cart.
class WholesaleTier {
  const WholesaleTier({required this.minBaseQuantity, required this.discountPercent});

  final double minBaseQuantity;
  final double discountPercent;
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
    this.status = ProductStatus.active,
    this.nearestExpiryDate,
    this.expiryDiscountBaseQuantity = 0,
    this.wholesaleTiers = const [],
  });

  final String id;
  final String name;
  final double price;

  /// Quantity the customer can actually buy, **in base units** — the
  /// backend's `saleableQuantity` (non-expired lots only), not the raw
  /// `stockQuantity`. Use [maxQuantityFor] to turn it into a count of a
  /// specific unit.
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

  /// Computed backend status — see [ProductStatus].
  final String status;

  /// Soonest expiry date among the stock on sale; only sent for products with
  /// an expiry discount.
  final DateTime? nearestExpiryDate;

  /// Base units on sale at the expiry discount, shared by all [units].
  final double expiryDiscountBaseQuantity;

  /// Smallest quantity first. Only `GET /products/{id}` sends them: always
  /// empty on a product from the list.
  final List<WholesaleTier> wholesaleTiers;

  /// Unit the tiers and [stock] are counted in.
  String get baseUnitName => units.where((u) => u.isDefault).firstOrNull?.name ?? '';

  bool get inStock => stock > 0;

  bool get isDiscontinued => status == ProductStatus.discontinue;

  /// Units a customer may choose: still attached to the product (`ACTIVE`)
  /// and offered for sale.
  List<ProductUnit> get sellableUnits => units.where((u) => u.isActive && u.isSale).toList();

  /// Largest number of [unit] the customer can buy right now. Stock is in
  /// base units, so a "box of 24" only counts once 24 base units are
  /// available. With no [unit] (unit-less product) the base count is used.
  int maxQuantityFor(ProductUnit? unit) {
    final factor = (unit?.conversionFactor ?? 1) <= 0 ? 1 : (unit?.conversionFactor ?? 1);
    return (stock / factor).floor();
  }

  /// Whether [unit] can be bought at least once at the current stock.
  bool isUnitAvailable(ProductUnit unit) => unit.isActive && unit.isSale && maxQuantityFor(unit) >= 1;

  /// Cap for a cart line of [unit], or `null` for "no cap". A product with
  /// no stock figure at all (`stock == 0`) is treated as uncapped here —
  /// the UI already refuses to add such a product, this only keeps the
  /// cart from clamping lines it has no information about.
  int? cartLimitFor(ProductUnit? unit) {
    if (stock <= 0) return null;
    final max = maxQuantityFor(unit);
    return max < 1 ? 1 : max;
  }

  /// Whether the product can be bought at all: still on sale, has stock, and
  /// (when it has units) at least one unit is available at that stock.
  bool get isPurchasable {
    if (status != ProductStatus.active || stock <= 0) return false;
    if (units.isEmpty) return true;
    return sellableUnits.any(isUnitAvailable);
  }

  /// The unit shown on the product card / used by default at checkout,
  /// picked from [sellableUnits] only: the base unit when it can be bought,
  /// else the first unit that can, else the base/first sellable unit (so a
  /// sold-out product still shows a unit and price). `null` when the product
  /// has no sellable unit.
  ProductUnit? get defaultUnit {
    final candidates = sellableUnits;
    if (candidates.isEmpty) return null;
    for (final unit in candidates) {
      if (unit.isDefault && isUnitAvailable(unit)) return unit;
    }
    for (final unit in candidates) {
      if (isUnitAvailable(unit)) return unit;
    }
    return candidates.firstWhere((u) => u.isDefault, orElse: () => candidates.first);
  }
}
