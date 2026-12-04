import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/product_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/cart_icon_button.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/utils/text_utils.dart';
import '../../domain/entities/product.dart';
import '../../../../core/network/api_error_messages.dart';

class CustomerShopScreen extends StatefulWidget {
  const CustomerShopScreen({super.key});

  @override
  State<CustomerShopScreen> createState() => _CustomerShopScreenState();
}

class _CustomerShopScreenState extends State<CustomerShopScreen> {
  final _productService = ProductService();
  final _search = TextEditingController();
  String _query = '';
  ProductCategoryOption? _categoryFilter;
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

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final categories = await _productService.getCategories();
      final response = await _productService.getAll();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _products = response.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải sản phẩm.');
        _isLoading = false;
      });
    }
  }

  List<Product> get _filtered {
    return _products.where((product) {
      final matchesQuery = matchesSearch(product.name, _query);
      final matchesCategory = _categoryFilter == null || product.categoryId == _categoryFilter!.id;
      return matchesQuery && matchesCategory;
    }).toList();
  }

  void _applySearch() => setState(() => _query = _search.text);

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _categoryFilter = null;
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
        body: Center(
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
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm sản phẩm',
                suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _applySearch, tooltip: 'Tìm kiếm'),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _applySearch(),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              children: [
                for (final category in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: AppChip.filter(
                      label: category.name,
                      selected: _categoryFilter?.id == category.id,
                      onSelected: (selected) => setState(() => _categoryFilter = selected ? category : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final filtered = _filtered;
                if (filtered.isEmpty) {
                  final isFiltering = _query.trim().isNotEmpty || _categoryFilter != null;
                  return isFiltering
                      ? StateMessage(
                          icon: Icons.search_off,
                          message: 'Không tìm thấy sản phẩm phù hợp.',
                          actionLabel: 'Xóa bộ lọc',
                          onAction: _clearFilters,
                        )
                      : const StateMessage(icon: Icons.storefront_outlined, message: 'Cửa hàng chưa có sản phẩm nào.');
                }
                const columns = 2;
                final cardWidth =
                    (constraints.maxWidth - AppSpacing.base * 2 - AppSpacing.md * (columns - 1)) / columns;
                // Square image + the card's text/add-to-cart block, computed
                // for the actual width and system text size — a fixed aspect
                // ratio overflowed on narrow screens or with larger text.
                final cardHeight = cardWidth + ProductCard.contentHeight(MediaQuery.textScalerOf(context)) + 1;
                return GridView.builder(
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
        ],
      ),
    );
  }
}

/// First-load placeholder mirroring the Shop layout: search field, category
/// chips, then a 2-column grid of [ShopProductCardSkeleton] using the same
/// padding, spacing and cell height as the real product grid.
class _ShopLoadingSkeleton extends StatelessWidget {
  const _ShopLoadingSkeleton();

  static const _chipWidths = [72.0, 96.0, 64.0, 88.0, 80.0];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải cửa hàng',
      liveRegion: true,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(AppSpacing.base),
            child: AppSkeleton(height: kMinInteractiveDimension, borderRadius: AppRadius.md),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              children: [
                for (final width in _chipWidths)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: Center(child: AppSkeleton(width: width, height: 32, borderRadius: AppRadius.sm)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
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
