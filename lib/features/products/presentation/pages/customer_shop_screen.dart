import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/product_card.dart';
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
                    child: FilterChip(
                      label: Text(category.name),
                      selected: _categoryFilter?.id == category.id,
                      onSelected: (selected) => setState(() => _categoryFilter = selected ? category : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: GridView.builder(
              // Extra bottom padding so the last row can scroll clear of the
              // cart FAB instead of sitting underneath it (the FAB floats
              // over the body, it doesn't reserve space in the layout).
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                AppSpacing.base,
                AppSpacing.base,
                AppSpacing.base + 72,
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                // Tall enough for a 2-line product name + brand + price
                // row without the card's bottom padding overflowing.
                childAspectRatio: 0.58,
              ),
              itemCount: _filtered.length,
              itemBuilder: (context, index) {
                final product = _filtered[index];
                return ProductCard(
                  product: product,
                  onTap: () => context.push(RoutePaths.customerProductDetailOf(product.id), extra: product),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
