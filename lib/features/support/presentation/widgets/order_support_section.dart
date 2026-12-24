import 'package:flutter/material.dart';

import '../../../../core/api/support_service.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/image_viewer.dart';
import '../../../orders/domain/entities/order.dart';
import '../../domain/entities/support_request.dart';
import '../pages/complaint_screen.dart';
import '../pages/refund_request_screen.dart';
import '../support_texts.dart';

/// "Hỗ trợ" on the order detail: what the customer can ask for right now, and
/// the requests already sent with their outcome. Takes no space when there is
/// neither.
///
/// The requests are read again when [refreshToken] changes (screen opened,
/// pulled to refresh, a notification about the order) or after sending one.
class OrderSupportSection extends StatefulWidget {
  const OrderSupportSection({
    super.key,
    required this.order,
    required this.service,
    required this.refreshToken,
    required this.onOpenOrder,
  });

  final Order order;
  final SupportService service;
  final int refreshToken;

  /// Opens another order (the replacement one).
  final ValueChanged<String> onOpenOrder;

  @override
  State<OrderSupportSection> createState() => _OrderSupportSectionState();
}

class _OrderSupportSectionState extends State<OrderSupportSection> with AutomaticKeepAliveClientMixin {
  /// Null until the first load finishes.
  List<SupportRequest>? _requests;
  bool _canRefund = false;
  bool _loadFailed = false;
  int _generation = 0;

  /// Inside a lazy list: don't reload every time it scrolls back into view.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OrderSupportSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    final order = widget.order;
    // Nothing can be asked for before the order is paid.
    if (order.status == OrderStatus.awaitingPayment) return;
    final generation = ++_generation;
    // Only these can be refunded; whether the order was paid is up to the BE.
    final mayRefund = order.status == OrderStatus.cancelled || order.status == OrderStatus.returned;
    try {
      final (requests, canRefund) = await (
        widget.service.getRequests(order.id),
        mayRefund ? widget.service.canRequestRefund(order.id) : Future.value(false),
      ).wait;
      if (!mounted || generation != _generation) return;
      setState(() {
        _requests = requests;
        _canRefund = canRefund;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() => _loadFailed = true);
    }
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (changed == true && mounted) _load();
  }

  void _complain(ComplaintKind kind) =>
      _open(ComplaintScreen(order: widget.order, kind: kind, service: widget.service));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final order = widget.order;
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final requests = _requests;

    final children = <Widget>[];
    if (_loadFailed) {
      // The buttons depend on what was already sent, so none is offered.
      children.add(
        Row(
          children: [
            Expanded(child: Text('Không tải được yêu cầu hỗ trợ.', style: muted)),
            TextButton(onPressed: _load, child: const Text('Tải lại')),
          ],
        ),
      );
    } else if (requests != null && order.status != OrderStatus.awaitingPayment) {
      if (_canRefund) {
        children.addAll([
          Text(
            'Đơn này đã thanh toán. Gửi thông tin tài khoản để cửa hàng hoàn ${formatVnd(order.total)} cho bạn.',
            style: theme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Yêu cầu hoàn tiền',
            size: AppButtonSize.lg,
            onPressed: () => _open(
              RefundRequestScreen(
                order: order,
                service: widget.service,
                // Newest first; a refund can only be asked for again after a rejection.
                rejected: requests
                    .where((r) => r.isRefund && r.status == SupportRequestStatus.rejected)
                    .firstOrNull,
              ),
            ),
          ),
        ]);
      }
      if (canReportMissingItem(order, requests)) {
        children.add(
          AppButton(
            label: 'Báo thiếu hàng',
            size: AppButtonSize.lg,
            variant: AppButtonVariant.outline,
            onPressed: () => _complain(ComplaintKind.missingItem),
          ),
        );
      }
      if (canReportLateDelivery(order, requests)) {
        children.add(
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _complain(ComplaintKind.lateDelivery),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: const Text('Đơn giao trễ? Báo cho cửa hàng'),
            ),
          ),
        );
      }
      for (final request in requests) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: _SupportRequestCard(request: request, order: order, onOpenOrder: widget.onOpenOrder),
          ),
        );
      }
    }
    if (children.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Hỗ trợ', style: theme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          ...children,
        ],
      ),
    );
  }
}

class _SupportRequestCard extends StatelessWidget {
  const _SupportRequestCard({required this.request, required this.order, required this.onOpenOrder});

  final SupportRequest request;
  final Order order;
  final ValueChanged<String> onOpenOrder;

  String _itemLabel(MissingItem missing) {
    for (final item in order.items) {
      if (item.id == missing.orderItemId) return '${item.productName} (${item.unitName}) x${missing.quantity}';
    }
    return 'Sản phẩm x${missing.quantity}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final isCompleted = request.status == SupportRequestStatus.completed;
    final amount = request.refundAmount;
    final bank = [
      if (request.bankName case final name?) name,
      if (request.accountNumber case final number?) maskAccountNumber(number),
    ].join(' ');
    final description = request.description;
    final response = request.responseText;
    final rejectReason = request.rejectReason;
    final proof = request.proofImageUrl;
    final replacementId = request.replacementOrderId;

    Widget link(String label, VoidCallback onPressed) => Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        child: Text(label),
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(supportRequestTitle(request), style: theme.titleSmall),
                    Text(formatDateTime(request.createdAt), style: muted),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              supportRequestBadge(request),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (amount != null) Text('Số tiền: ${formatVnd(amount)}', style: theme.bodyMedium),
          if (bank.isNotEmpty) Text('Tài khoản nhận: $bank', style: theme.bodyMedium),
          for (final item in request.items) Text('Thiếu: ${_itemLabel(item)}', style: theme.bodyMedium),
          if (description != null && description.isNotEmpty) Text(description, style: theme.bodyMedium),
          if (request.isReplacementCancelled) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Đơn giao bù trước đã bị hủy. Cửa hàng đang xử lý lại yêu cầu của bạn.', style: muted),
          ],
          if (request.evidenceUrls.isNotEmpty)
            link(
              'Xem ảnh đã gửi (${request.evidenceUrls.length})',
              () => showImageViewer(context, request.evidenceUrls),
            ),
          if (isCompleted && response != null && response.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Cửa hàng trả lời', style: muted),
            Text(response, style: theme.bodyMedium),
          ],
          if (isCompleted && proof != null && proof.isNotEmpty)
            link('Xem ảnh chuyển khoản', () => showImageViewer(context, [proof])),
          if (isCompleted && replacementId != null) link('Xem đơn giao bù', () => onOpenOrder(replacementId)),
          if (request.status == SupportRequestStatus.rejected && rejectReason != null && rejectReason.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Lý do từ chối: $rejectReason', style: theme.bodyMedium?.copyWith(color: AppColors.destructive)),
          ],
        ],
      ),
    );
  }
}
