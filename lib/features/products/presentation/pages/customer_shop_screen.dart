import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/filter_sheet.dart';
import '../../../../shared/widgets/product_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/cart_icon_button.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/utils/text_utils.dart';
import '../../domain/entities/product.dart';
import '../../../../core/network/api_error_messages.dart';

/// Price brackets of the filter sheet, in VND; [max] is exclusive.
const _priceRanges = <({String id, String label, double min, double max})>[
  (id: 'under50', label: 'Dưới 50.000đ', min: 0, max: 50000),
  (id: '50to100', label: '50.000đ – 100.000đ', min: 50000, max: 100000),
  (id: '100to200', label: '100.000đ – 200.000đ', min: 100000, max: 200000),
  (id: 'over200', label: 'Từ 200.000đ', min: 200000, max: double.infinity),
];

/// The price the product card shows.
double _priceOf(Product product) => product.defaultUnit?.price ?? product.price;

class CustomerShopScreen extends StatefulWidget {
  const CustomerShopScreen({super.key});

  @override
  State<CustomerShopScreen> createState() => _CustomerShopScreenState();
}

class _CustomerShopScreenState extends State<CustomerShopScreen> {
  final _productService = ProductService();
  final _search = TextEditingController();
  String _query = '';
  Map<String, Object> _filters = {};
  List<ProductCategoryOption> _categories = [];
  List<Product> _products = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// [refresh] is pull-to-refresh: the current grid (with its search and
  /// filters) stays on screen and a failure keeps it, showing a SnackBar
  /// instead of the error state.
  Future<void> _load({bool refresh = false}) async {
    if (!refresh) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final categories = await _productService.getCategories();
      final response = await _productService.getAll();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _products = response.data;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (refresh && _error == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể làm mới cửa hàng.'))));
        return;
      }
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải sản phẩm.');
        _isLoading = false;
      });
    }
  }

  List<Product> get _filtered {
    final categoryIds = _filters['category'] as Set<Object>?;
    final priceIds = _filters['price'] as Set<Object>?;
    final ranges = _priceRanges.where((r) => priceIds?.contains(r.id) ?? false).toList();
    final result = _products.where((product) {
      final price = _priceOf(product);
      return matchesSearch(product.name, _query) &&
          (categoryIds == null || categoryIds.contains(product.categoryId)) &&
          (ranges.isEmpty || ranges.any((r) => price >= r.min && price < r.max));
    }).toList();
    final sort = _filters['sort'];
    if (sort == 'priceAsc') result.sort((a, b) => _priceOf(a).compareTo(_priceOf(b)));
    if (sort == 'priceDesc') result.sort((a, b) => _priceOf(b).compareTo(_priceOf(a)));
    return result;
  }

  void _applySearch() => setState(() => _query = _search.text);

  Future<void> _openFilters() async {
    final result = await showFilterSheet(
      context,
      selected: _filters,
      groups: [
        if (_categories.isNotEmpty)
          FilterGroup(
            key: 'category',
            title: 'Danh mục',
            multiple: true,
            options: [for (final c in _categories) (value: c.id, label: c.name)],
          ),
        FilterGroup(
          key: 'price',
          title: 'Khoảng giá',
          multiple: true,
          columns: 2,
          options: [for (final r in _priceRanges) (value: r.id, label: r.label)],
        ),
        const FilterGroup(
          key: 'sort',
          title: 'Sắp xếp',
          defaultValue: 'default',
          options: [
            (value: 'default', label: 'Mặc định'),
            (value: 'priceAsc', label: 'Giá tăng dần'),
            (value: 'priceDesc', label: 'Giá giảm dần'),
          ],
        ),
      ],
    );
    if (result == null || !mounted) return;
    setState(() => _filters = result);
  }

  Future<void> _refresh() => _load(refresh: true);

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _filters = {};
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cửa hàng')),
        body: const _ShopLoadingSkeleton(),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cửa hàng')),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                        const SizedBox(height: AppSpacing.md),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(label: 'Thử lại', onPressed: _load),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cửa hàng'),
        actions: [
          IconButton(
            tooltip: 'Yêu cầu đặt sỉ',
            icon: const Icon(Icons.request_quote_outlined),
            onPressed: () => context.push(RoutePaths.customerRequestQuote),
          ),
        ],
      ),
      floatingActionButton: const CartFab(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Tìm kiếm sản phẩm',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: _applySearch,
                        tooltip: 'Tìm kiếm',
                      ),
                    ),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _applySearch(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilterButton(activeCount: _filters.length, onPressed: _openFilters),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final filtered = _filtered;
                  if (filtered.isEmpty) {
                    final isFiltering = _query.trim().isNotEmpty || _filters.isNotEmpty;
                    // Scrollable so the empty state can still be pulled to refresh.
                    return CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: isFiltering
                              ? StateMessage(
                                  icon: Icons.search_off,
                                  message: 'Không tìm thấy sản phẩm phù hợp.',
                                  actionLabel: 'Xóa bộ lọc',
                                  onAction: _clearFilters,
                                )
                              : const StateMessage(
                                  icon: Icons.storefront_outlined,
                                  message: 'Cửa hàng chưa có sản phẩm nào.',
                                ),
                        ),
                      ],
                    );
                  }
                  const columns = 2;
                  final cardWidth =
                      (constraints.maxWidth - AppSpacing.base * 2 - AppSpacing.md * (columns - 1)) / columns;
                  // Square image + the card's text/add-to-cart block, computed
                  // for the actual width and system text size — a fixed aspect
                  // ratio overflowed on narrow screens or with larger text.
                  final cardHeight = cardWidth + ProductCard.contentHeight(MediaQuery.textScalerOf(context)) + 1;
                  return GridView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // A new key per filter set starts the new results from the top.
                    key: ValueKey(Object.hashAll([_query, ..._filters.entries.map((e) => '${e.key}=${e.value}')])),
                    // Extra bottom padding so the last row can scroll clear of the
                    // cart FAB instead of sitting underneath it (the FAB floats
                    // over the body, it doesn't reserve space in the layout).
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.base,
                      AppSpacing.base,
                      AppSpacing.base,
                      AppSpacing.base + 72,
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: AppSpacing.md,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisExtent: cardHeight,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final product = filtered[index];
                      return ProductCard(
                        product: product,
                        onTap: () => context.push(RoutePaths.customerProductDetailOf(product.id), extra: product),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// First-load placeholder mirroring the Shop layout: search field and filter
/// button, then a 2-column grid of [ShopProductCardSkeleton] using the same
/// padding, spacing and cell height as the real product grid.
class _ShopLoadingSkeleton extends StatelessWidget {
  const _ShopLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải cửa hàng',
      liveRegion: true,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(AppSpacing.base),
            child: Row(
              children: [
                Expanded(
                  child: AppSkeleton(height: kMinInteractiveDimension, borderRadius: AppRadius.md),
                ),
                SizedBox(width: AppSpacing.sm),
                AppSkeleton(
                  width: kMinInteractiveDimension,
                  height: kMinInteractiveDimension,
                  borderRadius: AppRadius.md,
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const columns = 2;
                final cardWidth =
                    (constraints.maxWidth - AppSpacing.base * 2 - AppSpacing.md * (columns - 1)) / columns;
                final cardHeight = cardWidth + ProductCard.contentHeight(MediaQuery.textScalerOf(context)) + 1;
                return GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.base),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.md,
                    mainAxisExtent: cardHeight,
                  ),
                  itemCount: 6,
                  itemBuilder: (_, _) => const ShopProductCardSkeleton(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
