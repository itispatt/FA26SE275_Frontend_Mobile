import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/quote_service.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/line_price_breakdown.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../domain/entities/quote_request.dart';
import '../quote_status_style.dart';

/// Detail of one wholesale request (`GET /api/v1/request-quotes/{id}`): items,
/// contact info, who handled it, the reject reason / result note.
///
/// Pops with the loaded [QuoteRequest] when the customer taps "Sửa" so the
/// caller can open its edit form with full data (the list endpoint has no
/// items/content); pops with `null` otherwise. Callers should reload their
/// list on return since the request may have been cancelled here.
class CustomerRequestQuoteDetailScreen extends StatefulWidget {
  const CustomerRequestQuoteDetailScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  State<CustomerRequestQuoteDetailScreen> createState() => _CustomerRequestQuoteDetailScreenState();
}

class _CustomerRequestQuoteDetailScreenState extends State<CustomerRequestQuoteDetailScreen> {
  final _quoteService = QuoteService();

  QuoteRequest? _quote;
  String? _error;
  bool _isLoading = true;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final quote = await _quoteService.getById(widget.quoteId);
      if (!mounted) return;
      setState(() {
        _quote = quote;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải yêu cầu đặt sỉ.');
        _isLoading = false;
      });
    }
  }

  Future<void> _cancel() async {
    final quote = _quote!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy yêu cầu đặt sỉ'),
        content: const Text('Bạn có chắc muốn hủy yêu cầu này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Không')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hủy yêu cầu')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isCancelling = true);
    try {
      final result = await _quoteService.cancel(quote.id);
      if (!mounted) return;
      setState(() {
        _quote = result;
        _isCancelling = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã hủy yêu cầu đặt sỉ')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
      // Most likely the status moved on server-side (e.g. staff marked it
      // ORDERED); refresh so the screen shows what's actually allowed now.
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    return Scaffold(
      appBar: AppBar(title: Text(quote == null ? 'Chi tiết yêu cầu' : 'Yêu cầu #${quoteShortCode(quote.id)}')),
      body: _buildBody(context),
      bottomNavigationBar: quote == null || _isLoading ? null : _buildActions(quote),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading && _quote == null) return const _QuoteDetailSkeleton();
    if (_error != null && _quote == null) return StateMessage.error(message: _error!, onRetry: _load);
    final quote = _quote!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          _buildStatusCard(context, quote),
          const SizedBox(height: AppSpacing.md),
          _buildContactCard(context, quote),
          const SizedBox(height: AppSpacing.md),
          _buildItemsCard(context, quote),
        ],
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context, QuoteRequest quote) {
    final theme = Theme.of(context).textTheme;
    final status = quote.status;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    return AppCard(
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
                    Text(_statusHeadline(status), style: theme.titleMedium),
                    const SizedBox(height: 2),
                    Text('Gửi lúc ${formatQuoteDateTime(quote.createdAt)}', style: muted),
                  ],
                ),
              ),
              status.badge,
            ],
          ),
          if (quote.handledByName != null) ...[
            const SizedBox(height: AppSpacing.md),
            _infoRow(
              context,
              Icons.support_agent_outlined,
              'Nhân viên xử lý',
              quote.handledAt == null
                  ? quote.handledByName!
                  : '${quote.handledByName!} · ${formatQuoteDateTime(quote.handledAt!)}',
            ),
          ],
          if (status == QuoteStatus.rejected && (quote.rejectReason ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _callout(context, color: AppColors.destructive, icon: Icons.error_outline, text: 'Lý do từ chối: ${quote.rejectReason}'),
          ],
          if (status == QuoteStatus.ordered) ...[
            if ((quote.resultNote ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              _callout(context, color: AppColors.success, icon: Icons.sticky_note_2_outlined, text: 'Ghi chú: ${quote.resultNote}'),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              quote.orderCode != null
                  ? 'Nhân viên đã tạo đơn hàng ${quote.orderCode} cho yêu cầu này. Bạn có thể thanh toán và theo dõi đơn ngay.'
                  : 'Nhân viên đã tạo đơn hàng cho yêu cầu này. Bạn có thể thanh toán và theo dõi đơn trong mục Đơn hàng.',
              style: theme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: quote.orderCode != null ? 'Xem đơn hàng ${quote.orderCode}' : 'Xem đơn hàng',
              variant: AppButtonVariant.outline,
              // No linked order (marked ORDERED by hand, or an older request):
              // fall back to the order list.
              onPressed: () => quote.orderId != null
                  ? context.push(RoutePaths.customerOrderDetail, extra: quote.orderId)
                  : context.push(RoutePaths.customerOrderHistory),
            ),
          ],
          if (status == QuoteStatus.pending || status == QuoteStatus.inProgress) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              status == QuoteStatus.pending
                  ? 'Yêu cầu đang chờ nhân viên tiếp nhận. Bạn vẫn có thể sửa hoặc hủy yêu cầu.'
                  : 'Nhân viên sẽ liên hệ qua số ${quote.contactPhone} để xác nhận và tạo đơn cho bạn.',
              style: muted,
            ),
          ],
        ],
      ),
    );
  }

  String _statusHeadline(QuoteStatus status) {
    switch (status) {
      case QuoteStatus.pending:
        return 'Đang chờ tiếp nhận';
      case QuoteStatus.inProgress:
        return 'Đang được xử lý';
      case QuoteStatus.ordered:
        return 'Đã lên đơn hàng';
      case QuoteStatus.rejected:
        return 'Yêu cầu bị từ chối';
      case QuoteStatus.cancelled:
        return 'Bạn đã hủy yêu cầu';
    }
  }

  Widget _buildContactCard(BuildContext context, QuoteRequest quote) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Thông tin liên hệ', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          _infoRow(context, Icons.phone_outlined, 'Số điện thoại', quote.contactPhone),
          if ((quote.contactName ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _infoRow(context, Icons.person_outline, 'Tên liên hệ', quote.contactName!),
          ],
          if ((quote.content ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _infoRow(context, Icons.notes_outlined, 'Mô tả yêu cầu', quote.content!),
          ],
        ],
      ),
    );
  }

  Widget _buildItemsCard(BuildContext context, QuoteRequest quote) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Sản phẩm (${quote.items.length})', style: theme.titleMedium)),
              if (quote.pricing case final pricing?)
                Text(
                  pricing.isFinal ? 'Giá đã chốt' : 'Giá dự kiến',
                  style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < quote.items.length; i++) ...[
            if (i > 0) const Divider(height: AppSpacing.lg, color: AppColors.border),
            _buildItemRow(context, quote.items[i], quote.pricing),
          ],
          if (quote.pricing case final pricing?) ...[
            const Divider(height: AppSpacing.lg, color: AppColors.border),
            _buildTotals(context, pricing),
          ],
        ],
      ),
    );
  }

  Widget _buildTotals(BuildContext context, QuotePricing pricing) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final productsTotal = pricing.productsTotal;
    if (productsTotal == null) {
      return Text('Có sản phẩm hiện không đặt được nên chưa có tổng tiền. Nhân viên sẽ liên hệ với bạn.', style: muted);
    }

    final bold = theme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    Widget row(String label, double amount, {bool isDiscount = false, bool isTotal = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: isTotal ? bold : theme.bodyMedium)),
          Text(
            '${isDiscount ? '-' : ''}${formatVnd(amount)}',
            style: isTotal
                ? bold?.copyWith(color: AppColors.primary)
                : theme.bodyMedium?.copyWith(color: isDiscount ? AppColors.success : null),
          ),
        ],
      ),
    );

    if (pricing.isFinal) {
      return Column(
        children: [
          row('Tiền hàng', productsTotal),
          if (pricing.orderDiscountAmount > 0) row('Giảm giá đơn', pricing.orderDiscountAmount, isDiscount: true),
          if (pricing.voucherDiscountAmount > 0) row('Mã giảm giá', pricing.voucherDiscountAmount, isDiscount: true),
          row('Phí vận chuyển', pricing.shippingFee),
          if (pricing.total case final total?) row('Tổng thanh toán', total, isTotal: true),
        ],
      );
    }
    final before = pricing.subtotalBeforeDiscount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (before != null && pricing.discountAmount > 0) ...[
          row('Tổng giá gốc', before),
          row('Đã giảm', pricing.discountAmount, isDiscount: true),
        ],
        row('Tiền hàng dự kiến', productsTotal, isTotal: true),
        const SizedBox(height: AppSpacing.xs),
        Text('Giá có thể thay đổi đến khi nhân viên tạo đơn. Chưa gồm phí vận chuyển.', style: muted),
      ],
    );
  }

  Widget _buildItemRow(BuildContext context, QuoteItem item, QuotePricing? quotePricing) {
    final theme = Theme.of(context).textTheme;
    final pricing = quotePricing?.lines[item.productUnitId];
    // The backend returns null names when the unit/product was deleted since.
    final name = item.productName.isEmpty ? 'Sản phẩm không còn tồn tại' : item.productName;
    final sub = [
      // With a price, the unit is next to each quantity instead.
      if (pricing == null && item.unitName.isNotEmpty) item.unitName,
      if (item.sku.isNotEmpty) 'SKU ${item.sku}',
    ].join(' · ');
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name, style: theme.titleSmall),
        if (sub.isNotEmpty) Text(sub, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
      ],
    );
    if (pricing == null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: header),
          const SizedBox(width: AppSpacing.md),
          Text('x${item.quantity}', style: theme.titleSmall),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: AppSpacing.xs),
        LinePriceBreakdown(pricing: pricing, unitName: item.unitName),
      ],
    );
  }

  Widget _infoRow(BuildContext context, IconData icon, String label, String value) {
    final theme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.mutedForeground),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
              Text(value, style: theme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }

  Widget _callout(BuildContext context, {required Color color, required IconData icon, required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color))),
        ],
      ),
    );
  }

  Widget? _buildActions(QuoteRequest quote) {
    final canEdit = quote.status.isEditable;
    final canCancel = quote.status.isCancellable;
    if (!canEdit && !canCancel) return null;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Row(
            children: [
              if (canCancel)
                Expanded(
                  child: AppButton(
                    label: 'Hủy yêu cầu',
                    variant: AppButtonVariant.destructive,
                    isLoading: _isCancelling,
                    onPressed: _isCancelling ? null : _cancel,
                  ),
                ),
              if (canEdit && canCancel) const SizedBox(width: AppSpacing.sm),
              if (canEdit)
                Expanded(
                  child: AppButton(
                    label: 'Sửa yêu cầu',
                    onPressed: _isCancelling ? null : () => context.pop(quote),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// First-load placeholder: the three cards in page order — status (icon,
/// headline + time, badge, a note), contact info, requested items.
class _QuoteDetailSkeleton extends StatelessWidget {
  const _QuoteDetailSkeleton();

  static Widget _infoRow(double valueWidth) {
    return Row(
      children: [
        const AppSkeleton.circle(size: 18),
        const SizedBox(width: AppSpacing.sm),
        const AppSkeleton(width: 88, height: 12, borderRadius: 6),
        const Spacer(),
        AppSkeleton(width: valueWidth, height: 12, borderRadius: 6),
      ],
    );
  }

  static Widget _itemRow(double nameWidth) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          AppSkeleton(width: nameWidth, height: 14, borderRadius: 7),
          const Spacer(),
          const AppSkeleton(width: 40, height: 14, borderRadius: 7),
        ],
      ),
    );
  }

  static const _cardTitle = AppSkeleton(width: 140, height: 16, borderRadius: 8);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải yêu cầu đặt sỉ',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          const AppCard(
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
                          AppSkeleton(width: 150, height: 16, borderRadius: 8),
                          SizedBox(height: 6),
                          AppSkeleton(width: 120, height: 12, borderRadius: 6),
                        ],
                      ),
                    ),
                    AppSkeleton(width: 72, height: 22, borderRadius: AppRadius.full),
                  ],
                ),
                SizedBox(height: AppSpacing.md),
                LinesSkeleton(lines: 2),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _cardTitle,
                const SizedBox(height: AppSpacing.md),
                _infoRow(96),
                const SizedBox(height: AppSpacing.sm),
                _infoRow(120),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_cardTitle, const SizedBox(height: AppSpacing.xs), _itemRow(160), _itemRow(120), _itemRow(180)],
            ),
          ),
        ],
      ),
    );
  }
}
