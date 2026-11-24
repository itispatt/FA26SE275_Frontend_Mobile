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
  final _contactPhone = TextEditingController();
  final _contactName = TextEditingController();
  final List<QuoteItem> _selectedItems = [];

  /// The quote currently being edited (only possible while `PENDING`), or
  /// null when the form is building a brand-new request.
  QuoteRequest? _editingQuote;
  bool _showForm = false;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _phoneError;
  List<Product> _products = [];
  List<QuoteRequest> _quotes = [];

  static final _phoneRegExp = RegExp(r'^(0\d{9}|\+84\d{9})$');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _content.dispose();
    _contactPhone.dispose();
    _contactName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final productsResponse = await _productService.getAll();
      final quotesResponse = await _quoteService.getAll();
      final contactDefaults = await _quoteService.getContactDefaults();
      if (!mounted) return;
      setState(() {
        _products = productsResponse.data.where((p) => p.defaultUnit != null).toList();
        _quotes = quotesResponse.data;
        _contactPhone.text = contactDefaults.phone ?? '';
        _contactName.text = contactDefaults.fullName ?? '';
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _openNewForm() {
    setState(() {
      _editingQuote = null;
      _content.clear();
      _selectedItems.clear();
      _phoneError = null;
      _showForm = true;
    });
  }

  void _openEditForm(QuoteRequest quote) {
    setState(() {
      _editingQuote = quote;
      _content.text = quote.content ?? '';
      _contactPhone.text = quote.contactPhone;
      _contactName.text = quote.contactName ?? '';
      _selectedItems
        ..clear()
        ..addAll(quote.items);
      _phoneError = null;
      _showForm = true;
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
                subtitle: Text(product.defaultUnit!.name),
                onTap: () => Navigator.of(context).pop(product),
              ),
          ],
        ),
      ),
    );
    if (product == null) return;
    final unit = product.defaultUnit!;
    setState(() {
      final index = _selectedItems.indexWhere((d) => d.productUnitId == unit.id);
      if (index == -1) {
        _selectedItems.add(
          QuoteItem(productUnitId: unit.id, productId: product.id, productName: product.name, unitName: unit.name, quantity: 1),
        );
      } else {
        final item = _selectedItems[index];
        _selectedItems[index] = QuoteItem(
          productUnitId: item.productUnitId,
          productId: item.productId,
          productName: item.productName,
          unitName: item.unitName,
          quantity: item.quantity + 1,
        );
      }
    });
  }

  Future<void> _submit() async {
    final phone = _contactPhone.text.trim();
    final phoneValid = _phoneRegExp.hasMatch(phone);
    setState(() => _phoneError = phoneValid ? null : 'Số điện thoại không hợp lệ (vd: 0901234567)');
    if (!phoneValid || _selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !phoneValid
                ? 'Vui lòng nhập đúng định dạng số điện thoại liên hệ.'
                : 'Vui lòng chọn ít nhất một sản phẩm.',
          ),
        ),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    final dto = CreateQuoteRequestDTO(
      contactPhone: phone,
      contactName: _contactName.text.trim().isEmpty ? null : _contactName.text.trim(),
      content: _content.text.trim().isEmpty ? null : _content.text.trim(),
      items: [for (final item in _selectedItems) CreateQuoteItemDTO(productUnitId: item.productUnitId, quantity: item.quantity)],
    );
    try {
      final editing = _editingQuote;
      final result = editing != null ? await _quoteService.update(editing.id, dto) : await _quoteService.create(dto);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(editing != null ? 'Đã cập nhật yêu cầu báo giá' : 'Đã gửi yêu cầu báo giá')),
      );
      setState(() {
        if (editing != null) {
          _quotes = [for (final q in _quotes) if (q.id == editing.id) result else q];
        } else {
          _quotes = [result, ..._quotes];
        }
        _showForm = false;
        _isSubmitting = false;
        _content.clear();
        _selectedItems.clear();
        _editingQuote = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _cancelQuote(QuoteRequest quote) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy yêu cầu báo giá'),
        content: const Text('Bạn có chắc muốn hủy yêu cầu này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Không')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hủy yêu cầu')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final result = await _quoteService.cancel(quote.id);
      if (!mounted) return;
      setState(() {
        _quotes = [for (final q in _quotes) if (q.id == quote.id) result else q];
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yêu cầu đặt sỉ'),
        actions: [
          IconButton(
            icon: Icon(_showForm ? Icons.close : Icons.add),
            onPressed: () => _showForm ? setState(() => _showForm = false) : _openNewForm(),
          ),
        ],
      ),
      body: _showForm ? _buildForm(context) : _buildList(context),
    );
  }

  AppBadgeVariant _badgeVariant(QuoteStatus status) {
    switch (status) {
      case QuoteStatus.ordered:
        return AppBadgeVariant.primary;
      case QuoteStatus.rejected:
      case QuoteStatus.cancelled:
        return AppBadgeVariant.outline;
      case QuoteStatus.pending:
      case QuoteStatus.inProgress:
        return AppBadgeVariant.secondary;
    }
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
            Text('Chưa có yêu cầu đặt sỉ nào', style: theme.bodyMedium),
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
                  Text('Yêu cầu #${quote.id.substring(0, 8)}', style: theme.titleMedium),
                  const Spacer(),
                  AppBadge(label: quote.status.label, variant: _badgeVariant(quote.status)),
                ],
              ),
              Text(
                '${quote.createdAt.day}/${quote.createdAt.month}/${quote.createdAt.year}',
                style: theme.bodySmall,
              ),
              if ((quote.content ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(quote.content!, style: theme.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              if (quote.rejectReason != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text('Lý do từ chối: ${quote.rejectReason}', style: theme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text('${quote.itemCount} sản phẩm', style: theme.bodySmall),
              if (quote.status.isEditable || quote.status.isCancellable) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    if (quote.status.isEditable)
                      TextButton(onPressed: () => _openEditForm(quote), child: const Text('Sửa')),
                    if (quote.status.isCancellable)
                      TextButton(onPressed: () => _cancelQuote(quote), child: const Text('Hủy yêu cầu')),
                  ],
                ),
              ],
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
        Text(_editingQuote != null ? 'Sửa yêu cầu' : 'Yêu cầu mới', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        AppInput(
          controller: _contactPhone,
          label: 'Số điện thoại liên hệ',
          hintText: '09xxxxxxxx',
          errorText: _phoneError,
          keyboardType: TextInputType.phone,
          onChanged: (_) {
            if (_phoneError != null) setState(() => _phoneError = null);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInput(controller: _contactName, label: 'Tên liên hệ (không bắt buộc)'),
        const SizedBox(height: AppSpacing.sm),
        AppInput(
          controller: _content,
          label: 'Mô tả yêu cầu (không bắt buộc)',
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
              title: Text(item.productName.isEmpty ? item.productUnitId : item.productName),
              subtitle: item.unitName.isEmpty ? null : Text(item.unitName),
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
                        _selectedItems[index] = QuoteItem(
                          productUnitId: item.productUnitId,
                          productId: item.productId,
                          productName: item.productName,
                          unitName: item.unitName,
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
                      _selectedItems[index] = QuoteItem(
                        productUnitId: item.productUnitId,
                        productId: item.productId,
                        productName: item.productName,
                        unitName: item.unitName,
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
            Expanded(
              child: AppButton(
                label: _isSubmitting ? 'Đang gửi...' : 'Gửi yêu cầu',
                onPressed: _isSubmitting ? null : _submit,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
