import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../products/domain/entities/product.dart';
import '../../../../core/api/quote_service.dart';
import '../../data/models/create_quote_request_dto.dart';
import '../../domain/entities/quote_request.dart';
import '../../../../core/network/api_error_messages.dart';
import '../quote_status_style.dart';

class CustomerRequestQuoteScreen extends StatefulWidget {
  const CustomerRequestQuoteScreen({super.key, this.initialEditQuote});

  /// A fully loaded request (detail response) to open straight in the edit
  /// form once the screen has loaded.
  final QuoteRequest? initialEditQuote;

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

  /// Form contents as opened, to tell whether closing it would lose anything.
  String _formSnapshot = '';
  bool _isLoading = true;
  bool _isSubmitting = false;

  /// Request whose detail is being fetched before opening the edit form.
  String? _busyQuoteId;
  String? _phoneError;
  List<Product> _products = [];

  /// Categories for the product picker's chips — only those that have at
  /// least one requestable product, so a chip never leads to an empty list.
  List<ProductCategoryOption> _categories = [];
  List<QuoteRequest> _quotes = [];

  /// Status chip selected above the list; `null` = "Tất cả". Sent to the
  /// backend as `GET /request-quotes/me?status=`.
  QuoteStatus? _statusFilter;

  /// First page of a newly selected filter is loading.
  bool _isFilterLoading = false;

  /// First page of the selected filter failed to load (shown instead of the
  /// "no results" message, with a retry).
  String? _listError;

  /// Paging over `GET /request-quotes/me` (BE default size 20, newest first).
  int _page = 0;
  bool _hasMore = false;
  bool _isLoadingMore = false;
  bool _loadMoreFailed = false;

  /// Bumped on every first-page (re)load so a slower in-flight "load more"
  /// from before the reload can't append a stale page.
  int _listGeneration = 0;

  /// Backend limits (`RequestQuoteRequest`): contactName 150, content 1000.
  /// The phone field is capped by the 10/12-char format check below.
  static const _maxContactNameLength = 150;
  static const _maxContentLength = 1000;
  static const _maxPhoneLength = 12;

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
      // Wholesale requests may include out-of-stock products: the backend
      // only rejects DISCONTINUE products and inactive / non-sale units, and
      // staff can restock before creating the order.
      final productsResponse = await _productService.getAll(inStockOnly: false);
      // Already cached by getAll(), so this costs no extra request.
      final categories = await _productService.getCategories();
      final quotesResponse = await _quoteService.getAll();
      final contactDefaults = await _quoteService.getContactDefaults();
      if (!mounted) return;
      setState(() {
        _products = productsResponse.data.where((p) => !p.isDiscontinued && p.defaultUnit != null).toList();
        final usedCategoryIds = {for (final p in _products) p.categoryId};
        _categories = categories.where((c) => usedCategoryIds.contains(c.id)).toList();
        _quotes = quotesResponse.data;
        _page = 0;
        _hasMore = quotesResponse.hasNextPage;
        _contactPhone.text = contactDefaults.phone ?? '';
        _contactName.text = contactDefaults.fullName ?? '';
        _isLoading = false;
      });
      final initial = widget.initialEditQuote;
      if (initial != null && initial.status.isEditable) _openEditForm(initial);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
    }
  }

  /// Refetches the first page (pull-to-refresh, and after returning from the
  /// detail screen, where the request may have been cancelled).
  Future<void> _reloadQuotes({bool showError = false}) async {
    final generation = ++_listGeneration;
    try {
      final response = await _quoteService.getAll(status: _statusFilter);
      if (!mounted || generation != _listGeneration) return;
      setState(() {
        _isFilterLoading = false;
        _listError = null;
        _quotes = response.data;
        _page = 0;
        _hasMore = response.hasNextPage;
        _isLoadingMore = false;
        _loadMoreFailed = false;
      });
    } catch (e) {
      // Keep the current list; the detail screen already surfaced any error.
      if (!mounted || generation != _listGeneration) return;
      if (_isFilterLoading) {
        // The list was cleared for the new filter, so there's nothing to keep
        // showing: render the error in place of the list.
        setState(() {
          _isFilterLoading = false;
          _listError = displayErrorMessage(e, fallback: 'Không thể tải yêu cầu đặt sỉ.');
        });
        return;
      }
      if (!showError) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
    }
  }

  void _setStatusFilter(QuoteStatus? status) {
    if (status == _statusFilter) return;
    setState(() {
      _statusFilter = status;
      _isFilterLoading = true;
      _listError = null;
      _quotes = [];
      _hasMore = false;
    });
    _reloadQuotes(showError: true);
  }

  bool _matchesFilter(QuoteRequest quote) => _statusFilter == null || quote.status == _statusFilter;

  /// [_quotes] with [row] swapped in for the request of the same id, or
  /// dropped when its new status no longer matches the selected filter (e.g.
  /// cancelling while viewing "Đang chờ").
  List<QuoteRequest> _withRow(QuoteRequest row) => [
    for (final q in _quotes)
      if (q.id != row.id) q else if (_matchesFilter(row)) row,
  ];

  Future<void> _loadMore() async {
    if (!_hasMore || _isLoadingMore) return;
    final generation = _listGeneration;
    setState(() {
      _isLoadingMore = true;
      _loadMoreFailed = false;
    });
    try {
      final response = await _quoteService.getAll(status: _statusFilter, page: _page + 1);
      if (!mounted || generation != _listGeneration) return;
      setState(() {
        // A request created in this session shifts every page by one, so the
        // next page can repeat a row we already have.
        final known = {for (final q in _quotes) q.id};
        _quotes = [..._quotes, ...response.data.where((q) => !known.contains(q.id))];
        _page++;
        _hasMore = response.hasNextPage;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _listGeneration) return;
      setState(() {
        _isLoadingMore = false;
        _loadMoreFailed = true;
      });
    }
  }

  Future<void> _openDetail(QuoteRequest quote) async {
    final editQuote = await context.push<QuoteRequest>(RoutePaths.customerRequestQuoteDetailOf(quote.id));
    if (!mounted) return;
    if (editQuote != null && editQuote.status.isEditable) _openEditForm(editQuote);
    _reloadQuotes();
  }

  /// "Sửa" on a list row: the list endpoint (`RequestQuoteSummaryResponse`)
  /// has no `items`/`content`, and `PUT` replaces all of them, so the form
  /// must be filled from the detail response — otherwise saving would wipe
  /// the description and force re-picking every product.
  Future<void> _startEdit(QuoteRequest quote) async {
    if (_busyQuoteId != null) return;
    setState(() => _busyQuoteId = quote.id);
    try {
      final detail = await _quoteService.getById(quote.id);
      if (!mounted) return;
      setState(() {
        _busyQuoteId = null;
        _quotes = _withRow(detail);
      });
      if (!detail.status.isEditable) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Yêu cầu đã được nhân viên tiếp nhận nên không thể sửa nữa.')));
        return;
      }
      _openEditForm(detail);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyQuoteId = null);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
    }
  }

  void _openNewForm() {
    setState(() {
      _editingQuote = null;
      _content.clear();
      _selectedItems.clear();
      _phoneError = null;
      _showForm = true;
      _formSnapshot = _formState();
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
      _formSnapshot = _formState();
    });
  }

  Future<void> _pickProduct() async {
    final product = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        var query = '';
        String? categoryId;
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) => StatefulBuilder(
            builder: (context, setSheetState) {
              // Same matching as the shop screen: accent- and case-insensitive.
              final filtered = _products
                  .where((p) => matchesSearch(p.name, query) && (categoryId == null || p.categoryId == categoryId))
                  .toList();
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.base, 0, AppSpacing.base, AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Chọn sản phẩm', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          onChanged: (v) => setSheetState(() => query = v),
                          decoration: InputDecoration(
                            hintText: 'Tìm sản phẩm...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.input,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        if (_categories.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          SizedBox(
                            height: 36,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final category in _categories)
                                  Padding(
                                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                                    child: AppChip.filter(
                                      label: category.name,
                                      selected: categoryId == category.id,
                                      onSelected: (selected) =>
                                          setSheetState(() => categoryId = selected ? category.id : null),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(child: Text('Không tìm thấy sản phẩm', style: Theme.of(context).textTheme.bodyMedium))
                        : ListView.builder(
                            controller: scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                            itemCount: filtered.length,
                            itemBuilder: (context, i) {
                              final p = filtered[i];
                              return ListTile(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                                leading: _ProductThumb(name: p.name, imageUrl: p.imageUrl),
                                title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                subtitle: Text.rich(
                                  TextSpan(
                                    text: p.sellableUnits.length > 1
                                        ? '${p.sellableUnits.length} đơn vị'
                                        : p.defaultUnit!.label,
                                    children: [
                                      // Still requestable: staff restock before
                                      // creating the wholesale order. Judged
                                      // from stock only — the BE's INACTIVE
                                      // status also covers non-stock reasons
                                      // (unit config), so it can't mean
                                      // "hết hàng" by itself.
                                      if (p.sellableUnits.every((u) => !p.isUnitAvailable(u)))
                                        const TextSpan(
                                          text: ' · Tạm hết hàng',
                                          style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w500),
                                        ),
                                    ],
                                  ),
                                ),
                                trailing: const Icon(Icons.add_circle_outline, color: AppColors.primary),
                                onTap: () => Navigator.of(context).pop(p),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    if (product == null || !mounted) return;
    final unit = await _pickUnit(product);
    if (unit == null || !mounted) return;
    setState(() {
      final index = _selectedItems.indexWhere((d) => d.productUnitId == unit.id);
      if (index == -1) {
        _selectedItems.add(
          QuoteItem(
            productUnitId: unit.id,
            productId: product.id,
            productName: product.name,
            unitName: unit.name,
            quantity: 1,
          ),
        );
      } else {
        _changeQuantity(index, 1);
      }
    });
  }

  /// Lets the customer choose which unit to request (e.g. "Gói 1kg" vs
  /// "Bao 25kg"). The backend accepts any unit that is `ACTIVE` and on sale,
  /// regardless of current stock, so stock isn't checked here. Skipped when
  /// the product has a single sellable unit.
  Future<ProductUnit?> _pickUnit(Product product) async {
    final units = product.sellableUnits;
    if (units.length <= 1) return product.defaultUnit;
    return showModalBottomSheet<ProductUnit>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context).textTheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.base, 0, AppSpacing.base, AppSpacing.xs),
                  child: Text('Chọn đơn vị', style: theme.titleLarge),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.base, 0, AppSpacing.base, AppSpacing.sm),
                  child: Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    children: [
                      for (final unit in units)
                        ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
                          title: Text(unit.label),
                          // Retail price for reference only; the wholesale
                          // price is agreed with staff outside the app.
                          subtitle: Text.rich(
                            TextSpan(
                              text: 'Giá lẻ ${formatVnd(unit.price)}',
                              children: [
                                if (!product.isUnitAvailable(unit))
                                  const TextSpan(
                                    text: ' · Tạm hết hàng',
                                    style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w500),
                                  ),
                              ],
                            ),
                          ),
                          trailing: _selectedItems.any((i) => i.productUnitId == unit.id)
                              ? const Icon(Icons.check_circle, color: AppColors.primary)
                              : const Icon(Icons.add_circle_outline, color: AppColors.primary),
                          onTap: () => Navigator.of(context).pop(unit),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Product image for a quote line (the backend's quote items carry no image,
  /// so look it up from the loaded product list).
  String? _imageFor(QuoteItem item) {
    for (final p in _products) {
      if (p.id == item.productId) return p.imageUrl;
    }
    return null;
  }

  void _setQuantity(int index, int quantity) {
    final item = _selectedItems[index];
    _selectedItems[index] = QuoteItem(
      productUnitId: item.productUnitId,
      productId: item.productId,
      productName: item.productName,
      unitName: item.unitName,
      quantity: quantity,
    );
  }

  /// Adjusts the quantity of the item at [index]; removes it when it drops below 1.
  void _changeQuantity(int index, int delta) {
    final item = _selectedItems[index];
    final next = item.quantity + delta;
    if (next < 1) {
      _selectedItems.removeAt(index);
      return;
    }
    _selectedItems[index] = QuoteItem(
      productUnitId: item.productUnitId,
      productId: item.productId,
      productName: item.productName,
      unitName: item.unitName,
      quantity: next,
    );
  }

  String _formState() => [
    _content.text,
    _contactPhone.text,
    _contactName.text,
    for (final item in _selectedItems) '${item.productUnitId}x${item.quantity}',
  ].join('|');

  /// Shared by the X button, "Huỷ" and system Back.
  Future<void> _closeForm() async {
    if (_isSubmitting) return;
    if (_formState() != _formSnapshot) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Bỏ nội dung đã nhập?'),
          content: const Text('Các thay đổi trong yêu cầu này sẽ không được lưu.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Ở lại')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bỏ')),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    setState(() => _showForm = false);
  }

  Future<void> _submit() async {
    final phone = _contactPhone.text.trim();
    final phoneValid = _phoneRegExp.hasMatch(phone);
    setState(() => _phoneError = phoneValid ? null : 'Số điện thoại không hợp lệ (vd: 0901234567)');
    if (!phoneValid || _selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !phoneValid ? 'Vui lòng nhập đúng định dạng số điện thoại liên hệ.' : 'Vui lòng chọn ít nhất một sản phẩm.',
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
      items: [
        for (final item in _selectedItems)
          CreateQuoteItemDTO(productUnitId: item.productUnitId, quantity: item.quantity),
      ],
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
          _quotes = _withRow(result);
        } else if (_matchesFilter(result)) {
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể gửi yêu cầu báo giá.'))));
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
        _quotes = _withRow(result);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yêu cầu đặt sỉ')),
        body: const Column(
          children: [
            _QuoteFilterSkeleton(),
            Expanded(child: _QuoteListSkeleton()),
          ],
        ),
      );
    }

    return PopScope(
      // With the form open, Back returns to the list.
      canPop: !_showForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeForm();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_showForm ? (_editingQuote != null ? 'Sửa yêu cầu' : 'Yêu cầu mới') : 'Yêu cầu đặt sỉ'),
          leading: _showForm ? IconButton(icon: const Icon(Icons.close), tooltip: 'Đóng', onPressed: _closeForm) : null,
        ),
        body: _showForm ? _buildForm(context) : _buildList(context),
        floatingActionButton:
            _showForm || (_quotes.isEmpty && _statusFilter == null && !_isFilterLoading && _listError == null)
            ? null
            : FloatingActionButton.extended(
                onPressed: _openNewForm,
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.primaryForeground,
                icon: const Icon(Icons.add),
                label: const Text('Yêu cầu mới'),
              ),
        bottomNavigationBar: _showForm ? _buildFormActions(context) : null,
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
              child: const Icon(Icons.request_quote_outlined, size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.base),
            Text('Chưa có yêu cầu đặt sỉ nào', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Gửi yêu cầu để nhận báo giá cho đơn số lượng lớn.',
              textAlign: TextAlign.center,
              style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(label: 'Tạo yêu cầu đầu tiên', onPressed: _openNewForm),
          ],
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    // No requests at all yet: the onboarding empty state, without filters.
    if (_quotes.isEmpty && _statusFilter == null && !_isFilterLoading && _listError == null) {
      return _buildEmptyState(context);
    }
    return Column(
      children: [
        _buildStatusFilter(),
        Expanded(child: _buildListBody(context)),
      ],
    );
  }

  Widget _buildStatusFilter() {
    final options = <(QuoteStatus?, String)>[
      (null, 'Tất cả'),
      for (final status in QuoteStatus.values) (status, status.label),
    ];
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, 0),
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final (status, label) = options[i];
          return AppChip.choice(
            label: label,
            selected: _statusFilter == status,
            onSelected: (_) => _setStatusFilter(status),
          );
        },
      ),
    );
  }

  Widget _buildListBody(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    if (_isFilterLoading) return const _QuoteListSkeleton();
    if (_listError != null && _quotes.isEmpty) {
      return StateMessage.error(
        message: _listError!,
        onRetry: () {
          setState(() {
            _isFilterLoading = true;
            _listError = null;
          });
          _reloadQuotes(showError: true);
        },
      );
    }
    if (_quotes.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _reloadQuotes(showError: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 96),
            StateMessage(
              icon: Icons.filter_alt_off_outlined,
              message: 'Không có yêu cầu nào ở trạng thái "${_statusFilter!.label}".',
              actionLabel: 'Xem tất cả',
              onAction: () => _setStatusFilter(null),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _reloadQuotes(showError: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400 && !_loadMoreFailed) _loadMore();
          return false;
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.base, AppSpacing.base, 96),
          itemCount: _quotes.length + (_hasMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            if (index == _quotes.length) return _buildLoadMoreFooter();
            final quote = _quotes[index];
            final status = quote.status;
            final isBusy = _busyQuoteId == quote.id;
            return AppCard(
              onTap: () => _openDetail(quote),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: status.color.withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: Icon(status.icon, size: 20, color: status.color),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Yêu cầu #${quoteShortCode(quote.id)}', style: theme.titleMedium),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_outlined, size: 12, color: AppColors.mutedForeground),
                                const SizedBox(width: 4),
                                Text(
                                  formatQuoteDate(quote.createdAt),
                                  style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      AppBadge(label: status.label, variant: status.badgeVariant),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Divider(height: 1, color: AppColors.border),
                  ),
                  if ((quote.content ?? '').isNotEmpty) ...[
                    Text(quote.content!, style: theme.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.muted,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inventory_2_outlined, size: 14, color: AppColors.mutedForeground),
                        const SizedBox(width: 6),
                        Text(
                          '${quote.itemCount} sản phẩm',
                          style: theme.bodySmall?.copyWith(
                            color: AppColors.mutedForeground,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (quote.rejectReason != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.destructive.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline, size: 18, color: AppColors.destructive),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Lý do từ chối: ${quote.rejectReason}',
                              style: theme.bodySmall?.copyWith(color: AppColors.destructive),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (quote.status.isEditable || quote.status.isCancellable) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        if (quote.status.isEditable)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: isBusy ? null : () => _startEdit(quote),
                              icon: isBusy
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Sửa'),
                            ),
                          ),
                        if (quote.status.isEditable && quote.status.isCancellable) const SizedBox(width: AppSpacing.sm),
                        if (quote.status.isCancellable)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _cancelQuote(quote),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.destructive,
                                side: BorderSide(color: AppColors.destructive.withValues(alpha: 0.5)),
                              ),
                              icon: const Icon(Icons.close, size: 18),
                              label: const Text('Hủy yêu cầu'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Spinner while the next page loads; a manual button when it failed (or
  /// when the first page didn't fill the screen, so no scroll ever fires).
  Widget _buildLoadMoreFooter() {
    return Center(
      child: _isLoadingMore
          ? const Padding(padding: EdgeInsets.all(AppSpacing.sm), child: CircularProgressIndicator())
          : TextButton.icon(
              onPressed: () {
                setState(() => _loadMoreFailed = false);
                _loadMore();
              },
              icon: Icon(_loadMoreFailed ? Icons.refresh : Icons.expand_more),
              label: Text(_loadMoreFailed ? 'Không tải được, thử lại' : 'Xem thêm yêu cầu'),
            ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpacing.sm),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.base),
          ...children,
        ],
      ),
    );
  }

  Widget _buildItemRow(BuildContext context, int index) {
    final theme = Theme.of(context).textTheme;
    final item = _selectedItems[index];
    final name = item.productName.isEmpty ? item.productUnitId : item.productName;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      // Quantity stepper sits under the name (not beside it) so the name keeps
      // the full width and every control can have a 48dp touch target.
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProductThumb(name: name, imageUrl: _imageFor(item)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (item.unitName.isNotEmpty)
                  Text(item.unitName, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _QtyButton(
                        icon: Icons.remove,
                        tooltip: 'Giảm số lượng',
                        onPressed: item.quantity <= 1 ? null : () => setState(() => _changeQuantity(index, -1)),
                      ),
                      _QtyField(
                        key: ValueKey(item.productUnitId),
                        quantity: item.quantity,
                        onChanged: (q) => setState(() => _setQuantity(index, q)),
                      ),
                      _QtyButton(
                        icon: Icons.add,
                        tooltip: 'Tăng số lượng',
                        onPressed: () => setState(() => _changeQuantity(index, 1)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Xóa',
            icon: const Icon(Icons.delete_outline, color: AppColors.destructive, size: 20),
            onPressed: () => setState(() => _selectedItems.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        _sectionCard(
          context,
          icon: Icons.person_outline,
          title: 'Thông tin liên hệ',
          children: [
            AppInput(
              controller: _contactPhone,
              label: 'Số điện thoại liên hệ',
              hintText: '09xxxxxxxx',
              errorText: _phoneError,
              keyboardType: TextInputType.phone,
              maxLength: _maxPhoneLength,
              onChanged: (_) {
                if (_phoneError != null) setState(() => _phoneError = null);
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppInput(controller: _contactName, label: 'Tên liên hệ (không bắt buộc)', maxLength: _maxContactNameLength),
            const SizedBox(height: AppSpacing.md),
            AppInput(
              controller: _content,
              label: 'Mô tả yêu cầu (không bắt buộc)',
              hintText: 'Ví dụ: Tôi cần báo giá số lượng lớn cho...',
              maxLines: 4,
              maxLength: _maxContentLength,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _sectionCard(
          context,
          icon: Icons.inventory_2_outlined,
          title: 'Sản phẩm cần báo giá',
          children: [
            if (_selectedItems.isEmpty)
              InkWell(
                onTap: _pickProduct,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: CustomPaint(
                  painter: _DashedBorderPainter(color: AppColors.border, radius: AppRadius.lg),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add_shopping_cart_outlined, size: 28, color: AppColors.primary),
                          const SizedBox(height: AppSpacing.sm),
                          Text('Chưa chọn sản phẩm nào', style: theme.bodyMedium),
                          Text(
                            'Chạm để thêm sản phẩm',
                            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else ...[
              for (var i = 0; i < _selectedItems.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _buildItemRow(context, i),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _pickProduct,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Thêm sản phẩm'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildFormActions(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final count = _selectedItems.length;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.mutedForeground),
                  const SizedBox(width: 6),
                  Text(
                    count == 0 ? 'Chưa chọn sản phẩm' : 'Đã chọn $count sản phẩm',
                    style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(label: 'Hủy', variant: AppButtonVariant.outline, onPressed: _closeForm),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: _isSubmitting ? 'Đang gửi...' : 'Gửi yêu cầu',
                      onPressed: _isSubmitting ? null : _submit,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.name, this.imageUrl});

  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final fallback = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      color: AppColors.primaryContainer,
      child: Text(
        trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase(),
        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.onPrimaryContainer),
      ),
    );
    final url = imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: 48,
        height: 48,
        child: (url == null || url.isEmpty)
            ? fallback
            : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// Quantity input that can be typed into directly. Values below 1 are ignored
/// while typing and the field snaps back to the last valid quantity on blur.
class _QtyField extends StatefulWidget {
  const _QtyField({super.key, required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  State<_QtyField> createState() => _QtyFieldState();
}

class _QtyFieldState extends State<_QtyField> {
  late final TextEditingController _controller = TextEditingController(text: '${widget.quantity}');
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _restore();
    });
  }

  @override
  void didUpdateWidget(_QtyField old) {
    super.didUpdateWidget(old);
    // Sync after +/- taps; don't fight the user while they are typing.
    if (!_focus.hasFocus && _controller.text != '${widget.quantity}') {
      _controller.text = '${widget.quantity}';
    }
  }

  void _restore() {
    final parsed = int.tryParse(_controller.text);
    if (parsed == null || parsed < 1) _controller.text = '${widget.quantity}';
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 6,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: Theme.of(context).textTheme.titleSmall,
        decoration: const InputDecoration(
          isDense: true,
          counterText: '',
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 8),
        ),
        onChanged: (v) {
          final parsed = int.tryParse(v);
          if (parsed != null && parsed >= 1) widget.onChanged(parsed);
        },
        onSubmitted: (_) => _restore(),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Standard IconButton size: 48x48 touch target (Material minimum).
    return IconButton(iconSize: 18, tooltip: tooltip, icon: Icon(icon), onPressed: onPressed);
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color || old.radius != radius;
}

/// Placeholder for the status filter chip row (same 56dp strip and padding).
class _QuoteFilterSkeleton extends StatelessWidget {
  const _QuoteFilterSkeleton();

  static const _chipWidths = [64.0, 96.0, 88.0, 80.0, 96.0];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, 0),
        itemCount: _chipWidths.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, i) => Center(child: AppSkeleton(width: _chipWidths[i], height: 32, borderRadius: AppRadius.sm)),
      ),
    );
  }
}

/// Placeholder quote cards: status icon, "Yêu cầu #…" + date, status badge,
/// divider, two lines of content and the item-count pill.
class _QuoteListSkeleton extends StatelessWidget {
  const _QuoteListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải yêu cầu đặt sỉ',
      liveRegion: true,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (_, _) => const AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppSkeleton.circle(size: 40),
                  SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeleton(width: 140, height: 16, borderRadius: 8),
                        SizedBox(height: 6),
                        AppSkeleton(width: 90, height: 12, borderRadius: 6),
                      ],
                    ),
                  ),
                  AppSkeleton(width: 72, height: 22, borderRadius: AppRadius.full),
                ],
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Divider(height: 1),
              ),
              LinesSkeleton(lines: 2),
              SizedBox(height: AppSpacing.sm),
              AppSkeleton(width: 100, height: 24, borderRadius: AppRadius.full),
            ],
          ),
        ),
      ),
    );
  }
}
