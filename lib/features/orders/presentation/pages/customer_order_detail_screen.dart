import 'dart:async';

import 'package:flutter/material.dart';
import '../../../notifications/domain/entities/notification.dart';
import '../../../../shared/widgets/stepper_animated.dart';
import '../../../../core/realtime/notification_center.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/order_status_badge.dart';
import '../../../../core/api/order_service.dart';
import '../../../../core/api/payment_service.dart';
import '../../../../core/api/support_service.dart';
import '../../../payments/presentation/pages/payos_checkout_screen.dart';
import '../../../support/presentation/widgets/order_support_section.dart';
import '../../data/order_payment_poller.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/order_history.dart';
import '../order_texts.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../shared/widgets/line_price_breakdown.dart';

/// `GET /orders/me` only returns an `OrderSummaryResponse` (id/status/total),
/// not the full detail — so this screen is always navigated to with just an
/// [orderId] and fetches the full [Order] itself, rather than receiving one
/// pre-built from the list screen.
class CustomerOrderDetailScreen extends StatefulWidget {
  const CustomerOrderDetailScreen({
    super.key,
    required this.orderId,
    this.orderService,
    this.paymentService,
    this.supportService,
    this.paymentPollInterval = const Duration(seconds: 3),
  });

  final String orderId;

  /// Default to the real services; a test passes ones built on a fake Dio.
  final OrderService? orderService;
  final PaymentService? paymentService;
  final SupportService? supportService;

  /// Gap between re-reads of an unpaid PAYOS order while waiting for the
  /// webhook.
  final Duration paymentPollInterval;

  @override
  State<CustomerOrderDetailScreen> createState() => _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState extends State<CustomerOrderDetailScreen> with WidgetsBindingObserver {
  static const _timeline = [
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.readyToShip,
    OrderStatus.shipping,
    OrderStatus.delivered,
  ];

  /// One per [_timeline] status.
  static const _steps = [
    StepData(title: 'Chờ xác nhận', icon: Icons.receipt_long_outlined, description: 'Đơn đang chờ cửa hàng xác nhận.'),
    StepData(title: 'Đã xác nhận', icon: Icons.thumb_up_outlined, description: 'Cửa hàng đã xác nhận và đang chuẩn bị hàng.'),
    StepData(title: 'Chờ lấy hàng', icon: Icons.inventory_2_outlined, description: 'Đã đóng gói, chờ đơn vị vận chuyển lấy hàng.'),
    StepData(title: 'Đang giao', icon: Icons.local_shipping_outlined, description: 'Đơn hàng đang trên đường đến bạn.'),
    StepData(title: 'Đã giao', icon: Icons.home_outlined),
  ];

  /// Delivered is the end, so every step reads as done; an order not in the
  /// timeline (awaiting payment) has not started.
  static int _activeStep(OrderStatus status) =>
      status == OrderStatus.delivered ? _timeline.length : _timeline.indexOf(status);

  late final OrderService _orderService = widget.orderService ?? OrderService();
  late final PaymentService _paymentService = widget.paymentService ?? PaymentService();
  late final SupportService _supportService = widget.supportService ?? SupportService();

  /// Bumped whenever the support requests should be read again.
  int _supportToken = 0;
  Order? _order;
  bool _isLoading = true;
  bool _isActionInProgress = false;
  String? _error;

  /// `GET /orders/{id}/history`, oldest first. Loaded separately from the
  /// order: a failure here only affects the timeline section, never the
  /// rest of the screen.
  List<OrderHistoryEntry>? _history;
  bool _historyFailed = false;
  bool _historyExpanded = false;
  int _historyGeneration = 0;

  /// True while [_watchPayment] is re-reading an unpaid PAYOS order.
  bool _isWatching = false;

  /// Bumped by every [_watchPayment], so an older poll stops when a newer one
  /// starts (e.g. "Kiểm tra lại" tapped during the automatic one).
  int _watchGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final live = NotificationCenter.instance;
    _liveSubscriptions = [
      // The backend notifies the customer when the order changes status.
      live.incoming
          .where((n) => n.refType == NotificationRefType.order && n.refId == widget.orderId)
          .listen((_) => _reloadLive()),
      // Pushes sent while the socket was down are never re-sent.
      live.connected.listen((_) => _reloadLive()),
    ];
    _load(watchIfUnpaid: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _liveSubscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  late final List<StreamSubscription<Object?>> _liveSubscriptions;

  /// Refreshes in place, so the stepper animates to the new status.
  void _reloadLive() {
    if (mounted && _order != null) _load(silent: true);
  }

  /// Back from a banking app (or the browser) after paying: the order may have
  /// moved on, so look again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && (_order?.canPayAgain ?? false) && !_isWatching) {
      _watchPayment();
    }
  }

  /// [silent] keeps the current content on screen (pull-to-refresh) instead of
  /// swapping it for a spinner. [watchIfUnpaid] is for the first load only:
  /// arriving from checkout, a PAYOS order can still read `AWAITING_PAYMENT`
  /// for a few seconds after paying, until the webhook lands.
  Future<void> _load({bool silent = false, bool watchIfUnpaid = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final order = await _orderService.getById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
        _error = null;
        _isLoading = false;
        _supportToken++;
      });
      _loadHistory();
      if (watchIfUnpaid && order.canPayAgain) _watchPayment();
    } catch (e) {
      if (!mounted) return;
      if (silent && _order != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'Không thể làm mới đơn hàng.'))));
        return;
      }
      setState(() {
        _error = apiErrorMessage(e, fallback: 'Không thể tải đơn hàng.');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHistory() async {
    final generation = ++_historyGeneration;
    if (_historyFailed) setState(() => _historyFailed = false);
    try {
      final history = await _orderService.getHistory(widget.orderId);
      if (!mounted || generation != _historyGeneration) return;
      setState(() => _history = history);
    } catch (_) {
      if (!mounted || generation != _historyGeneration) return;
      setState(() => _historyFailed = true);
    }
  }

  Future<void> _watchPayment() async {
    final generation = ++_watchGeneration;
    setState(() => _isWatching = true);
    await pollUntilPaid(
      interval: widget.paymentPollInterval,
      fetch: () => _orderService.getById(widget.orderId),
      isCancelled: () => !mounted || generation != _watchGeneration,
      onUpdate: (order) {
        if (!mounted) return;
        final statusChanged = order.status != _order?.status;
        setState(() {
          _order = order;
          if (statusChanged) _supportToken++;
        });
        // Paid: the timeline gained a "đã thanh toán" entry.
        if (statusChanged) _loadHistory();
      },
    );
    if (mounted && generation == _watchGeneration) setState(() => _isWatching = false);
  }

  /// "Pay again": `payos-link` hands back the still-valid link or a fresh one.
  /// A null `checkoutUrl` means the order was paid in the meantime.
  Future<void> _payAgain() async {
    setState(() => _isActionInProgress = true);
    try {
      final link = await _paymentService.createPayosLink(widget.orderId);
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      if (!link.isAlreadyPaid) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => PayosCheckoutScreen(checkoutUrl: link.checkoutUrl!)),
        );
        if (!mounted) return;
      }
      // Whether the page was closed or the order was already paid, the
      // order's own status is the truth — read it, waiting for the webhook.
      _watchPayment();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'Không mở được trang thanh toán.'))));
      // The order left AWAITING_PAYMENT (paid, cancelled or expired) meanwhile: show its real status.
      if (backendErrorCode(e) == 'ORDER_NOT_AWAITING_PAYMENT') _load(silent: true);
    }
  }

  Future<bool> _confirmCancel(Order order) async {
    final message = cancelConfirmationMessage(order);
    if (message == null) return true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hủy đơn hàng'),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Giữ đơn')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.destructive),
            child: const Text('Hủy đơn'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _cancel() async {
    final order = _order;
    if (order == null || !await _confirmCancel(order)) return;
    if (!mounted) return;
    setState(() => _isActionInProgress = true);
    try {
      final updated = await _orderService.cancel(widget.orderId);
      if (!mounted) return;
      // The poll (if running) is now pointless: the order is cancelled.
      _watchGeneration++;
      setState(() {
        _order = updated;
        _isActionInProgress = false;
        _isWatching = false;
        _supportToken++;
      });
      _loadHistory();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(cancelSuccessMessage(updated, wasPaid: order.isPaidOnline))));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'Hủy đơn hàng không thành công.'))));
    }
  }

  Future<void> _confirmReceived() async {
    setState(() => _isActionInProgress = true);
    try {
      final updated = await _orderService.confirmReceived(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _isActionInProgress = false;
      });
      _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, fallback: 'Xác nhận đã nhận hàng không thành công.'))));
    }
  }

  /// `10.0` -> `10`, `12.5` -> `12,5` (Vietnamese decimal comma).
  String _formatPercent(double value) {
    final text = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();
    return text.replaceAll('.', ',');
  }

  String get _paymentMethodLabel {
    switch (_order!.paymentMethod) {
      case OrderPaymentMethod.payos:
      case OrderPaymentMethod.bankTransfer:
        return 'Chuyển khoản';
      case OrderPaymentMethod.cod:
        return _order!.isReplacement ? 'Không phải trả tiền' : 'Thanh toán khi nhận hàng';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đơn hàng')),
        body: _OrderDetailSkeleton(timelineSteps: _timeline.length),
      );
    }
    if (_error != null || _order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đơn hàng')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                const SizedBox(height: AppSpacing.md),
                Text(_error ?? 'Không tìm thấy đơn hàng.', textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                AppButton(label: 'Thử lại', onPressed: _load),
              ],
            ),
          ),
        ),
      );
    }
    final order = _order!;
    final theme = Theme.of(context).textTheme;
    final supportOnTop = order.status == OrderStatus.cancelled || order.status == OrderStatus.returned;

    return Scaffold(
      appBar: AppBar(title: Text(order.code)),
      body: _refreshable(ListView(
        // Always scrollable so pull-to-refresh also works on a short order.
        physics: const AlwaysScrollableScrollPhysics(),
        // + bottom system inset: this route sits outside the tab shell, so
        // nothing else keeps the action buttons clear of the gesture bar.
        padding: EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.base,
          AppSpacing.base,
          AppSpacing.base + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              Text('Trạng thái', style: theme.titleMedium),
              const Spacer(),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // A returned order left the delivery path, so the stepper has no step for it.
          if (order.status == OrderStatus.returned)
            Text(
              'Đơn hàng đã được hoàn về cửa hàng.',
              style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
            )
          else if (order.status != OrderStatus.cancelled)
            StepperAnimated(steps: _steps, activeIndex: _activeStep(order.status))
          else ...[
            if (order.cancelReason != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Đã hủy: ${order.cancelReason}', style: theme.bodySmall?.copyWith(color: AppColors.destructive)),
            ],
            // The backend refunds the voucher on every cancel.
            if (order.hasVoucher) ...[
              const SizedBox(height: AppSpacing.xs),
              Text('Mã giảm giá ${order.voucherCode} đã được hoàn lại.', style: theme.bodySmall?.copyWith(color: AppColors.success)),
            ],
          ],
          if (order.canPayAgain) ...[
            const SizedBox(height: AppSpacing.md),
            _buildPaymentPending(theme),
          ],
          if (order.isReplacement) ...[
            const SizedBox(height: AppSpacing.md),
            _buildReplacementNotice(order, theme),
          ],
          // A dead order is mostly opened to get the money back, so right here;
          // otherwise after the totals.
          if (supportOnTop) _buildSupport(order),
          const SizedBox(height: AppSpacing.lg),
          Text('Địa chỉ giao hàng', style: theme.titleSmall),
          Text(order.fullAddress, style: theme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          Text('${order.receiverName} · ${order.receiverPhone}', style: theme.bodySmall),
          if (order.carrierName != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Text('Đơn vị vận chuyển: ${order.carrierName}${order.shippingService != null ? ' (${order.shippingService})' : ''}', style: theme.bodySmall),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                order.paymentMethod == OrderPaymentMethod.cod ? Icons.payments_outlined : Icons.account_balance_outlined,
                size: 16,
                color: AppColors.mutedForeground,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('Thanh toán: $_paymentMethodLabel', style: theme.bodySmall),
            ],
          ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.sticky_note_2_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text('Ghi chú: ${order.note}', style: theme.bodySmall)),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Sản phẩm', style: theme.titleSmall),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: switch (item.pricing) {
                final pricing? => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(item.productName, style: theme.titleSmall),
                    LinePriceBreakdown(pricing: pricing, unitName: item.unitName),
                  ],
                ),
                null => Row(
                  children: [
                    Expanded(child: Text('${item.productName} (${item.unitName}) x${item.quantity}')),
                    Text(formatVnd(item.lineTotal)),
                  ],
                ),
              },
            ),
          const Divider(),
          Row(
            children: [
              const Text('Tiền hàng'),
              const Spacer(),
              Text(formatVnd(order.productsPrice)),
            ],
          ),
          // Staff's manual wholesale discount (`OrderResponse.discountAmount`),
          // applied before the voucher.
          if (order.hasStaffDiscount)
            Row(
              children: [
                Expanded(child: Text('Giảm giá sỉ (${_formatPercent(order.discountPercent)}%)')),
                Text('-${formatVnd(order.discountAmount)}', style: const TextStyle(color: AppColors.success)),
              ],
            ),
          // The discount actually charged (`OrderResponse.voucherDiscountAmount`),
          // not the estimate shown at checkout.
          if (order.hasVoucher)
            Row(
              children: [
                Expanded(child: Text('Mã giảm giá (${order.voucherCode})')),
                Text('-${formatVnd(order.voucherDiscountAmount)}', style: const TextStyle(color: AppColors.success)),
              ],
            ),
          Row(
            children: [
              const Text('Phí vận chuyển'),
              const Spacer(),
              Text(formatVnd(order.shippingFee)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Text('Tổng cộng', style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(
                formatVnd(order.total),
                style: theme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          if (!supportOnTop) _buildSupport(order),
          const SizedBox(height: AppSpacing.lg),
          _buildHistory(theme),
          const SizedBox(height: AppSpacing.xl),
          if (order.canCancel)
            AppButton(
              label: 'Hủy đơn hàng',
              variant: AppButtonVariant.destructive,
              isLoading: _isActionInProgress,
              onPressed: _isActionInProgress ? null : _cancel,
            ),
          if (order.canConfirmReceived) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Xác nhận đã nhận hàng',
              isLoading: _isActionInProgress,
              onPressed: _isActionInProgress ? null : _confirmReceived,
            ),
          ],
        ],
      )),
    );
  }

  Widget _buildSupport(Order order) => OrderSupportSection(
    order: order,
    service: _supportService,
    refreshToken: _supportToken,
    onOpenOrder: _openOrder,
  );

  void _openOrder(String orderId) => Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => CustomerOrderDetailScreen(orderId: orderId)));

  Widget _buildReplacementNotice(Order order, TextTheme theme) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.redeem_outlined, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Đơn giao bù', style: theme.titleSmall),
                Text(
                  'Cửa hàng gửi bù phần hàng bị thiếu, bạn không phải trả tiền và không cần làm gì thêm.',
                  style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                ),
                if (order.originalOrderId case final originalId?)
                  TextButton(
                    onPressed: () => _openOrder(originalId),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('Xem đơn gốc'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.hour)}:${two(d.minute)} ${two(d.day)}/${two(d.month)}/${d.year}';
  }

  /// Vertical timeline from `/history`, newest on top, behind a dropdown
  /// header that starts closed.
  Widget _buildHistory(TextTheme theme) {
    final history = _history;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    Widget body;
    if (_historyFailed && history == null) {
      body = Row(
        children: [
          Expanded(child: Text('Không tải được lịch sử đơn hàng.', style: muted)),
          TextButton(onPressed: _loadHistory, child: const Text('Thử lại')),
        ],
      );
    } else if (history == null) {
      body = Semantics(
        label: 'Đang tải lịch sử đơn hàng',
        liveRegion: true,
        child: const _OrderHistorySkeleton(),
      );
    } else if (history.isEmpty) {
      body = Text('Chưa có lịch sử cho đơn hàng này.', style: muted);
    } else {
      final entries = history.reversed.toList();
      body = Column(
        children: [
          for (var i = 0; i < entries.length; i++)
            _buildHistoryRow(theme, entries[i], isLatest: i == 0, isLast: i == entries.length - 1),
        ],
      );
    }
    final content = _historyExpanded
        ? Padding(padding: const EdgeInsets.only(top: AppSpacing.sm), child: body)
        : const SizedBox(width: double.infinity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _historyExpanded,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => setState(() => _historyExpanded = !_historyExpanded),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
              child: Row(
                children: [
                  Expanded(child: Text('Lịch sử đơn hàng', style: theme.titleSmall)),
                  AnimatedRotation(
                    turns: _historyExpanded ? 0.5 : 0,
                    duration: _expandDuration(context),
                    child: const Icon(Icons.expand_more, color: AppColors.mutedForeground),
                  ),
                ],
              ),
            ),
          ),
        ),
        // AnimatedSize breaks on a zero duration, so "reduce motion" skips it.
        if (MediaQuery.disableAnimationsOf(context))
          content
        else
          AnimatedSize(
            duration: _expandDuration(context),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: content,
          ),
      ],
    );
  }

  Duration _expandDuration(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250);

  Widget _buildHistoryRow(TextTheme theme, OrderHistoryEntry entry, {required bool isLatest, required bool isLast}) {
    final isCancel = entry.action == OrderHistoryAction.cancelled;
    final dotColor = !isLatest
        ? AppColors.mutedForeground
        : (isCancel ? AppColors.destructive : AppColors.primary);
    final detail = orderHistoryDetail(entry);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: isLatest ? 12 : 10,
                  height: isLatest ? 12 : 10,
                  decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                ),
                if (!isLast) Expanded(child: Container(width: 2, color: AppColors.border)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    orderHistoryTitle(entry),
                    style: (isLatest ? theme.titleSmall : theme.bodyMedium)?.copyWith(
                      color: isLatest && isCancel ? AppColors.destructive : null,
                    ),
                  ),
                  if (detail != null) Text(detail, style: theme.bodySmall),
                  Text(_formatDateTime(entry.createdAt), style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _refreshable(Widget child) => RefreshIndicator(onRefresh: () => _load(silent: true), child: child);

  /// Shown for a PAYOS order that has not been paid (yet). Either the customer
  /// closed the payment page, or the webhook hasn't landed — [_isWatching]
  /// covers the second case while the automatic re-check runs.
  Widget _buildPaymentPending(TextTheme theme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.hourglass_top_outlined, size: 18, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Text('Đơn hàng đang chờ thanh toán', style: theme.titleSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _isWatching
                ? 'Đang kiểm tra thanh toán của bạn…'
                : 'Hoàn tất thanh toán qua PayOS để cửa hàng xử lý đơn. Nếu bạn đã thanh toán, hãy bấm "Kiểm tra lại".',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Tiến hành thanh toán',
            isLoading: _isActionInProgress,
            onPressed: _isActionInProgress ? null : _payAgain,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: _isWatching ? 'Đang kiểm tra…' : 'Kiểm tra lại',
            variant: AppButtonVariant.outline,
            onPressed: _isWatching || _isActionInProgress ? null : _watchPayment,
          ),
        ],
      ),
    );
  }
}

/// First-load placeholder mirroring the order detail layout section by
/// section (status → timeline → address → shipping/payment → items →
/// totals → history), so the page fills in without jumping.
class _OrderDetailSkeleton extends StatelessWidget {
  const _OrderDetailSkeleton({required this.timelineSteps});

  final int timelineSteps;

  static Widget _amountRow({double labelWidth = 88, double valueWidth = 72, double height = 14}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          AppSkeleton(width: labelWidth, height: height, borderRadius: height / 2),
          const Spacer(),
          AppSkeleton(width: valueWidth, height: height, borderRadius: height / 2),
        ],
      ),
    );
  }

  static Widget _iconRow(double width) {
    return Row(
      children: [
        const AppSkeleton.circle(size: 16),
        const SizedBox(width: AppSpacing.xs),
        AppSkeleton(width: width, height: 12, borderRadius: 6),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải chi tiết đơn hàng',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          // Status + badge
          const Row(
            children: [
              AppSkeleton(width: 88, height: 18, borderRadius: 9),
              Spacer(),
              AppSkeleton(width: 84, height: 24, borderRadius: AppRadius.full),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Progress stepper
          const SizedBox(height: 16),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              for (var i = 0; i < timelineSteps; i++)
                const Expanded(
                  child: Column(
                    children: [
                      SizedBox(height: 46, child: Center(child: AppSkeleton.circle(size: 32))),
                      AppSkeleton(width: 40, height: 10, borderRadius: 5),
                    ],
                  ),
                ),
            ],
          ),
          // The current step's description line.
          const SizedBox(height: AppSpacing.md),
          const Center(child: AppSkeleton(width: 220, height: 12, borderRadius: 6)),
          const SizedBox(height: AppSpacing.lg),
          // Shipping address
          const AppSkeleton(width: 128, height: 14, borderRadius: 7),
          const SizedBox(height: AppSpacing.sm),
          const LinesSkeleton(lines: 2),
          const SizedBox(height: AppSpacing.sm),
          _iconRow(180),
          const SizedBox(height: AppSpacing.sm),
          _iconRow(140),
          const SizedBox(height: AppSpacing.lg),
          // Items
          const AppSkeleton(width: 80, height: 14, borderRadius: 7),
          const SizedBox(height: AppSpacing.xs),
          _amountRow(labelWidth: 200),
          _amountRow(labelWidth: 160),
          _amountRow(labelWidth: 180),
          const Divider(),
          // Totals
          _amountRow(),
          _amountRow(labelWidth: 104, valueWidth: 56),
          const SizedBox(height: AppSpacing.xs),
          _amountRow(labelWidth: 96, valueWidth: 96, height: 18),
          const SizedBox(height: AppSpacing.lg),
          // History
          const AppSkeleton(width: 120, height: 14, borderRadius: 7),
        ],
      ),
    );
  }
}

/// Placeholder for the order history timeline: dot + title + timestamp rows.
class _OrderHistorySkeleton extends StatelessWidget {
  const _OrderHistorySkeleton();

  static const rows = 3;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows - 1 ? 0 : AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 20,
                  child: Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Center(child: AppSkeleton.circle(size: 10)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed widths per row so they differ but never change on rebuild.
                    AppSkeleton(width: 160.0 - i * 24, height: 14, borderRadius: 7),
                    const SizedBox(height: 6),
                    const AppSkeleton(width: 110, height: 12, borderRadius: 6),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
