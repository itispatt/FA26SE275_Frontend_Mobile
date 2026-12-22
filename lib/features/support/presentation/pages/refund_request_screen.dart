import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/api/support_service.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../orders/domain/entities/order.dart';
import '../../data/vn_banks.dart';
import '../../domain/entities/support_request.dart';

/// Bank details for `POST /orders/{id}/refund-requests`. Pops `true` when the
/// order's requests changed (sent, or no longer allowed) and must be reloaded.
class RefundRequestScreen extends StatefulWidget {
  const RefundRequestScreen({super.key, required this.order, required this.service, this.rejected});

  final Order order;
  final SupportService service;

  /// The refund request the shop turned down, if any: its bank details are
  /// filled in so only what was wrong has to be typed again.
  final SupportRequest? rejected;

  @override
  State<RefundRequestScreen> createState() => _RefundRequestScreenState();
}

class _RefundRequestScreenState extends State<RefundRequestScreen> {
  static final _accountPattern = RegExp(r'^[0-9]{6,20}$');

  final _otherBank = TextEditingController();
  final _accountNumber = TextEditingController();
  final _accountHolder = TextEditingController();

  /// A [vnBanks] entry, [_other], or null until picked.
  String? _bank;
  bool _submitted = false;
  bool _isSending = false;

  static const _other = 'Ngân hàng khác';

  /// What the form opened with.
  late final List<String?> _initial;

  List<String?> get _values => [_bank, _otherBank.text, _accountNumber.text, _accountHolder.text];

  @override
  void initState() {
    super.initState();
    final rejected = widget.rejected;
    final bank = rejected?.bankName ?? '';
    if (bank.isNotEmpty) {
      _bank = vnBanks.contains(bank) ? bank : _other;
      if (_bank == _other) _otherBank.text = bank;
    }
    _accountNumber.text = rejected?.accountNumber ?? '';
    _accountHolder.text = rejected?.accountHolder ?? '';
    _initial = _values;
  }

  @override
  void dispose() {
    _otherBank.dispose();
    _accountNumber.dispose();
    _accountHolder.dispose();
    super.dispose();
  }

  String get _bankName => _bank == _other ? _otherBank.text.trim() : _bank ?? '';

  String? get _bankError => _submitted && _bank == null ? 'Vui lòng chọn ngân hàng.' : null;
  String? get _otherBankError =>
      _submitted && _bank == _other && _otherBank.text.trim().isEmpty ? 'Vui lòng nhập tên ngân hàng.' : null;
  String? get _accountError =>
      _submitted && !_accountPattern.hasMatch(_accountNumber.text) ? 'Số tài khoản gồm 6-20 chữ số.' : null;
  String? get _holderError =>
      _submitted && _accountHolder.text.trim().isEmpty ? 'Vui lòng nhập tên chủ tài khoản.' : null;

  bool get _isDirty => !listEquals(_values, _initial);

  Future<void> _pickBank() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _BankSheet(otherLabel: _other),
    );
    if (picked != null && mounted) setState(() => _bank = picked);
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if ([_bankError, _otherBankError, _accountError, _holderError].any((e) => e != null)) return;
    final holder = _accountHolder.text.trim().toUpperCase();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kiểm tra lại thông tin'),
        content: Text(
          '$_bankName\n${_accountNumber.text}\n$holder\n\n'
          'Cửa hàng sẽ chuyển ${formatVnd(widget.order.total)} vào tài khoản này. '
          'Yêu cầu đã gửi thì không sửa được.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Sửa lại')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Gửi yêu cầu')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSending = true);
    try {
      await widget.service.createRefund(
        widget.order.id,
        bankName: _bankName,
        accountNumber: _accountNumber.text,
        accountHolder: holder,
      );
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu hoàn tiền.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không gửi được yêu cầu, vui lòng thử lại.'))),
      );
      // Nothing left to retry here: let the order screen show the real state.
      const stale = {'REFUND_ORDER_STATUS_INVALID', 'REFUND_ORDER_NOT_PAID', 'REFUND_ALREADY_REQUESTED'};
      if (stale.contains(backendErrorCode(e))) return Navigator.of(context).pop(true);
      setState(() => _isSending = false);
    }
  }

  Future<void> _leave() async {
    final discard = await confirmDiscard(
      context,
      title: 'Bỏ yêu cầu?',
      message: 'Thông tin bạn vừa nhập sẽ không được lưu.',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_isDirty && !_isSending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isSending) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Yêu cầu hoàn tiền')),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Số tiền hoàn', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                        Text('Đơn ${widget.order.code}', style: theme.bodyMedium),
                      ],
                    ),
                  ),
                  Text(
                    formatVnd(widget.order.total),
                    style: theme.titleLarge?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (widget.rejected?.rejectReason case final reason? when reason.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Lần trước bị từ chối: $reason',
                style: theme.bodyMedium?.copyWith(color: AppColors.destructive),
              ),
              Text(
                'Thông tin cũ đã được điền sẵn, hãy kiểm tra và sửa lại trước khi gửi.',
                style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppFieldLabel('Ngân hàng *', hasError: _bankError != null),
            InkWell(
              onTap: _isSending ? null : _pickBank,
              child: InputDecorator(
                isEmpty: _bank == null,
                decoration: InputDecoration(
                  hintText: 'Chọn ngân hàng',
                  errorText: _bankError,
                  suffixIcon: const Icon(Icons.expand_more),
                ),
                child: _bank == null ? null : Text(_bank!, style: theme.bodyLarge),
              ),
            ),
            if (_bank == _other) ...[
              const SizedBox(height: AppSpacing.md),
              AppFieldLabel('Tên ngân hàng *', hasError: _otherBankError != null),
              TextField(
                controller: _otherBank,
                enabled: !_isSending,
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(errorText: _otherBankError),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppFieldLabel('Số tài khoản *', hasError: _accountError != null),
            TextField(
              controller: _accountNumber,
              enabled: !_isSending,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(20)],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(errorText: _accountError),
            ),
            const SizedBox(height: AppSpacing.md),
            AppFieldLabel('Tên chủ tài khoản *', hasError: _holderError != null),
            TextField(
              controller: _accountHolder,
              enabled: !_isSending,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(150)],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: 'VD: NGUYEN VAN A', errorText: _holderError),
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(label: 'Gửi yêu cầu', size: AppButtonSize.lg, isLoading: _isSending, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// Searchable bank list; the "other" entry always stays visible.
class _BankSheet extends StatefulWidget {
  const _BankSheet({required this.otherLabel});

  final String otherLabel;

  @override
  State<_BankSheet> createState() => _BankSheetState();
}

class _BankSheetState extends State<_BankSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final banks = vnBanks.where((b) => b.toLowerCase().contains(query)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(hintText: 'Tìm ngân hàng', prefixIcon: Icon(Icons.search)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView(
                children: [
                  for (final bank in banks)
                    ListTile(title: Text(bank), onTap: () => Navigator.of(context).pop(bank)),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: Text(widget.otherLabel),
                    onTap: () => Navigator.of(context).pop(widget.otherLabel),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
