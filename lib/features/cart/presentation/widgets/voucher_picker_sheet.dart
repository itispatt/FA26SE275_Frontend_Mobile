import 'package:flutter/material.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../vouchers/domain/entities/voucher.dart';
import '../../../vouchers/presentation/voucher_format.dart';

/// Bottom sheet listing `GET /vouchers/available`, where the customer ticks
/// one voucher — or types a code by hand — and the checkout validates it.
///
/// The sheet owns no pricing logic: [onApply] (the checkout's
/// `CheckoutPricingController.applyVoucher`) returns a Vietnamese error
/// message or null on success, and [onRemove] drops the applied voucher. On
/// success the sheet closes; on failure it stays open and shows the message.
Future<void> showVoucherPickerSheet(
  BuildContext context, {
  required Future<VoucherPage> Function(int page) loadVouchers,
  required String? appliedCode,
  required double subtotal,
  required Future<String?> Function(String code) onApply,
  required Future<void> Function() onRemove,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => VoucherPickerSheet(
      loadVouchers: loadVouchers,
      appliedCode: appliedCode,
      subtotal: subtotal,
      onApply: onApply,
      onRemove: onRemove,
    ),
  );
}

class VoucherPickerSheet extends StatefulWidget {
  const VoucherPickerSheet({
    super.key,
    required this.loadVouchers,
    required this.appliedCode,
    required this.subtotal,
    required this.onApply,
    required this.onRemove,
  });

  final Future<VoucherPage> Function(int page) loadVouchers;
  final String? appliedCode;

  /// Goods total of the order, only used to grey out vouchers whose minimum
  /// order isn't met. The backend's `VOUCHER_MIN_ORDER_NOT_MET` still decides.
  final double subtotal;
  final Future<String?> Function(String code) onApply;
  final Future<void> Function() onRemove;

  @override
  State<VoucherPickerSheet> createState() => _VoucherPickerSheetState();
}

class _VoucherPickerSheetState extends State<VoucherPickerSheet> {
  final _manualCode = TextEditingController();
  final List<Voucher> _vouchers = [];
  int _nextPage = 0;
  bool _hasNextPage = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _loadError;

  /// Code currently being validated, or null. Disables every control so a
  /// second tap can't start a second validation.
  String? _applying;
  String? _applyError;

  bool get _busy => _applying != null;

  @override
  void initState() {
    super.initState();
    _loadFirstPage();
  }

  @override
  void dispose() {
    _manualCode.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final page = await widget.loadVouchers(0);
      if (!mounted) return;
      setState(() {
        _vouchers
          ..clear()
          ..addAll(page.data);
        _nextPage = 1;
        _hasNextPage = page.hasNextPage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = apiErrorMessage(
          e,
          fallback: 'Không tải được danh sách mã giảm giá.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasNextPage) return;
    setState(() => _isLoadingMore = true);
    try {
      final page = await widget.loadVouchers(_nextPage);
      if (!mounted) return;
      setState(() {
        _vouchers.addAll(page.data);
        _nextPage++;
        _hasNextPage = page.hasNextPage;
        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingMore = false;
        _applyError = apiErrorMessage(
          e,
          fallback: 'Không tải thêm được mã giảm giá.',
        );
      });
    }
  }

  bool _isApplied(String code) =>
      widget.appliedCode != null &&
      widget.appliedCode!.toUpperCase() == code.trim().toUpperCase();

  Future<void> _apply(String code) async {
    setState(() {
      _applying = code;
      _applyError = null;
    });
    final error = await widget.onApply(code);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _applying = null;
        _applyError = error;
      });
    }
  }

  Future<void> _remove() async {
    setState(() {
      _applying = '';
      _applyError = null;
    });
    await widget.onRemove();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _onTileTap(Voucher voucher) {
    if (_busy) return;
    if (_isApplied(voucher.code)) {
      _remove();
    } else {
      _apply(voucher.code);
    }
  }

  void _onManualApply() {
    if (_busy) return;
    final code = _manualCode.text.trim();
    if (code.isEmpty) {
      setState(() => _applyError = 'Vui lòng nhập mã giảm giá.');
      return;
    }
    _apply(code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            0,
            AppSpacing.base,
            AppSpacing.base,
          ),
          children: [
            Text('Mã giảm giá', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AppInput(
                    controller: _manualCode,
                    hintText: 'Nhập mã giảm giá',
                    enabled: !_busy,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AppButton(
                    label: 'Áp dụng',
                    isLoading:
                        _busy &&
                        _applying == _manualCode.text.trim() &&
                        _manualCode.text.trim().isNotEmpty,
                    onPressed: _busy ? null : _onManualApply,
                  ),
                ),
              ],
            ),
            if (_applyError != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _applyError!,
                style: theme.bodySmall?.copyWith(color: AppColors.destructive),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Mã đang có', style: theme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            ..._buildList(theme),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildList(TextTheme theme) {
    if (_isLoading) {
      return [
        Semantics(
          label: 'Đang tải mã giảm giá',
          liveRegion: true,
          child: const Column(
            children: [_VoucherTileSkeleton(), _VoucherTileSkeleton(), _VoucherTileSkeleton()],
          ),
        ),
      ];
    }
    if (_loadError != null) {
      return [
        Text(
          _loadError!,
          style: theme.bodySmall?.copyWith(color: AppColors.destructive),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'Thử lại',
          variant: AppButtonVariant.outline,
          onPressed: _loadFirstPage,
        ),
      ];
    }
    if (_vouchers.isEmpty) {
      return [
        Text(
          'Hiện chưa có mã giảm giá nào.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
        ),
      ];
    }
    return [
      for (final voucher in _vouchers)
        _VoucherTile(
          voucher: voucher,
          selected: _isApplied(voucher.code),
          meetsMinOrder: voucher.meetsMinOrder(widget.subtotal),
          isApplying:
              _applying != null &&
              _applying!.toUpperCase() == voucher.code.toUpperCase(),
          enabled: !_busy,
          onTap: () => _onTileTap(voucher),
        ),
      if (_hasNextPage)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: AppButton(
            label: 'Xem thêm',
            variant: AppButtonVariant.outline,
            isLoading: _isLoadingMore,
            onPressed: _isLoadingMore || _busy ? null : _loadMore,
          ),
        ),
    ];
  }
}

class _VoucherTile extends StatelessWidget {
  const _VoucherTile({
    required this.voucher,
    required this.selected,
    required this.meetsMinOrder,
    required this.isApplying,
    required this.enabled,
    required this.onTap,
  });

  final Voucher voucher;
  final bool selected;
  final bool meetsMinOrder;
  final bool isApplying;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final minOrder = voucherMinOrderText(voucher);
    final details = [
      voucherExpiryText(voucher),
      voucherRemainingText(voucher),
    ].whereType<String>().join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Opacity(
        opacity: meetsMinOrder ? 1 : 0.6,
        child: Material(
          color: selected ? AppColors.primaryContainer : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            onTap: enabled ? onTap : null,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  isApplying
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : Checkbox(
                          value: selected,
                          onChanged: enabled ? (_) => onTap() : null,
                        ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          voucher.name.isEmpty ? voucher.code : voucher.name,
                          style: theme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        AppBadge(
                          label: voucher.code,
                          variant: AppBadgeVariant.outline,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          voucherBenefitText(voucher),
                          style: theme.bodyMedium?.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                        if (voucher.description.isNotEmpty)
                          Text(voucher.description, style: theme.bodySmall),
                        if (minOrder != null)
                          Text(
                            meetsMinOrder
                                ? minOrder
                                : '$minOrder — chưa đủ điều kiện',
                            style: theme.bodySmall?.copyWith(
                              color: meetsMinOrder
                                  ? AppColors.mutedForeground
                                  : AppColors.warning,
                            ),
                          ),
                        if (details.isNotEmpty)
                          Text(
                            details,
                            style: theme.bodySmall?.copyWith(
                              color: AppColors.mutedForeground,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Placeholder shaped like [_VoucherTile]: checkbox, name, code badge,
/// benefit line and one condition line, in the same bordered box.
class _VoucherTileSkeleton extends StatelessWidget {
  const _VoucherTileSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.all(15),
              child: AppSkeleton(width: 18, height: 18, borderRadius: 2),
            ),
            SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSkeleton(width: 150, height: 14, borderRadius: 7),
                  SizedBox(height: 6),
                  AppSkeleton(width: 72, height: 20, borderRadius: AppRadius.full),
                  SizedBox(height: AppSpacing.sm),
                  AppSkeleton(width: 120, height: 14, borderRadius: 7),
                  SizedBox(height: 6),
                  AppSkeleton(width: 170, height: 12, borderRadius: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
