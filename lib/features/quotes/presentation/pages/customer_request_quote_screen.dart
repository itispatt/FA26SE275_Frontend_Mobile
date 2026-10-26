import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../core/api/product_service.dart';
import '../../../products/domain/entities/product.dart';
import '../../../../core/api/quote_service.dart';
import '../../data/models/create_quote_request_dto.dart';
import '../../domain/entities/quote_request.dart';

class CustomerRequestQuoteScreen extends StatefulWidget {
  const CustomerRequestQuoteScreen({super.key});

  @override
  State<CustomerRequestQuoteScreen> createState() => _CustomerRequestQuoteScreenState();
}

class _CustomerRequestQuoteScreenState extends State<CustomerRequestQuoteScreen> {
  final _productService = ProductService();
  final _quoteService = QuoteService();
  final _content = TextEditingController();
  final List<QuoteDetail> _selectedItems = [];
  bool _showForm = false;
  bool _isLoading = true;
  List<Product> _products = [];
  List<QuoteRequest> _quotes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final productsResponse = await _productService.getAll();
    final quotesResponse = await _quoteService.getAll();
    if (!mounted) return;
    setState(() {
      _products = productsResponse.data;
      _quotes = quotesResponse.data;
      _isLoading = false;
    });
  }

  Future<void> _pickProduct() async {
    final product = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        expand: false,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            Text('Chọn sản phẩm', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            for (final product in _products)
              ListTile(
                title: Text(product.name),
                onTap: () => Navigator.of(context).pop(product),
              ),
          ],
        ),
      ),
    );
    if (product == null) return;
    setState(() {
      final index = _selectedItems.indexWhere((d) => d.productId == product.id);
      if (index == -1) {
        _selectedItems.add(QuoteDetail(productId: product.id, productName: product.name, quantity: 1));
      } else {
        _selectedItems[index] = QuoteDetail(
          productId: product.id,
          productName: product.name,
          quantity: _selectedItems[index].quantity + 1,
        );
      }
    });
  }

  Future<void> _submit() async {
    if (_content.text.trim().isEmpty || _selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập mô tả và chọn ít nhất một sản phẩm.')),
      );
      return;
    }
    final dto = CreateQuoteRequestDTO(
      content: _content.text.trim(),
      details: [
        for (final item in _selectedItems)
          CreateQuoteDetailDTO(productId: item.productId, productName: item.productName, quantity: item.quantity),
      ],
    );
    final created = await _quoteService.create(dto);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu báo giá')));
    setState(() {
      _quotes = [created, ..._quotes];
      _showForm = false;
      _content.clear();
      _selectedItems.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu báo giá'),
        actions: [
          IconButton(
            icon: Icon(_showForm ? Icons.close : Icons.add),
            onPressed: () => setState(() => _showForm = !_showForm),
          ),
        ],
      ),
      body: _showForm ? _buildForm(context) : _buildList(context),
    );
  }

  Widget _buildList(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    if (_quotes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.request_quote_outlined, size: 40, color: AppColors.mutedForeground),
            const SizedBox(height: AppSpacing.md),
            Text('Chưa có yêu cầu báo giá nào', style: theme.bodyMedium),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.base),
      itemCount: _quotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final quote = _quotes[index];
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Yêu cầu #${quote.id}', style: theme.titleMedium),
                  const Spacer(),
                  AppBadge(
                    label: quote.status == QuoteStatus.responded ? 'Đã phản hồi' : 'Đang chờ',
                    variant: quote.status == QuoteStatus.responded ? AppBadgeVariant.primary : AppBadgeVariant.outline,
                  ),
                ],
              ),
              Text(
                '${quote.createdAt.day}/${quote.createdAt.month}/${quote.createdAt.year}',
                style: theme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(quote.content, style: theme.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [for (final detail in quote.details) Chip(label: Text('${detail.productName} x${detail.quantity}'))],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        Text('Yêu cầu mới', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        AppInput(
          controller: _content,
          label: 'Mô tả yêu cầu của bạn',
          hintText: 'Ví dụ: Tôi cần báo giá số lượng lớn cho...',
          maxLines: 4,
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Sản phẩm', style: theme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (_selectedItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('Chưa chọn sản phẩm nào', style: theme.bodySmall),
          )
        else
          for (final item in _selectedItems)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.productName),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => setState(() {
                      final index = _selectedItems.indexOf(item);
                      if (item.quantity <= 1) {
                        _selectedItems.removeAt(index);
                      } else {
                        _selectedItems[index] = QuoteDetail(
                          productId: item.productId,
                          productName: item.productName,
                          quantity: item.quantity - 1,
                        );
                      }
                    }),
                  ),
                  Text('${item.quantity}'),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => setState(() {
                      final index = _selectedItems.indexOf(item);
                      _selectedItems[index] = QuoteDetail(
                        productId: item.productId,
                        productName: item.productName,
                        quantity: item.quantity + 1,
                      );
                    }),
                  ),
                ],
              ),
            ),
        TextButton.icon(onPressed: _pickProduct, icon: const Icon(Icons.add), label: const Text('Thêm sản phẩm')),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Hủy',
                variant: AppButtonVariant.outline,
                onPressed: () => setState(() => _showForm = false),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: AppButton(label: 'Gửi yêu cầu', onPressed: _submit)),
          ],
        ),
      ],
    );
  }
}
