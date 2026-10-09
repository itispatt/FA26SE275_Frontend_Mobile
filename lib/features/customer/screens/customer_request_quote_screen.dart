import 'package:flutter/material.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/product.dart';
import '../../../core/models/quote.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_input.dart';

class CustomerRequestQuoteScreen extends StatefulWidget {
  const CustomerRequestQuoteScreen({super.key});

  @override
  State<CustomerRequestQuoteScreen> createState() => _CustomerRequestQuoteScreenState();
}

class _CustomerRequestQuoteScreenState extends State<CustomerRequestQuoteScreen> {
  final _content = TextEditingController();
  final List<QuoteDetail> _selectedItems = [];
  bool _showForm = false;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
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
            Text('Select a product', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            for (final product in mockProducts)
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

  void _submit() {
    if (_content.text.trim().isEmpty || _selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a description and at least one product.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Quote request sent (mock)')));
    setState(() {
      _showForm = false;
      _content.clear();
      _selectedItems.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Request a quote'),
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
    if (mockQuotes.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.request_quote_outlined, size: 40, color: AppColors.mutedForeground),
            const SizedBox(height: AppSpacing.md),
            Text('No quote requests yet', style: theme.bodyMedium),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.base),
      itemCount: mockQuotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final quote = mockQuotes[index];
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Request #${quote.id}', style: theme.titleMedium),
                  const Spacer(),
                  AppBadge(
                    label: quote.status == QuoteStatus.responded ? 'Responded' : 'Pending',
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
        Text('New request', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        AppInput(
          controller: _content,
          label: 'Describe your request',
          hintText: 'e.g. I need a bulk quote for...',
          maxLines: 4,
        ),
        const SizedBox(height: AppSpacing.md),
        Text('Products', style: theme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (_selectedItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('No products selected yet', style: theme.bodySmall),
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
        TextButton.icon(onPressed: _pickProduct, icon: const Icon(Icons.add), label: const Text('Add product')),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.outline,
                onPressed: () => setState(() => _showForm = false),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: AppButton(label: 'Send request', onPressed: _submit)),
          ],
        ),
      ],
    );
  }
}
