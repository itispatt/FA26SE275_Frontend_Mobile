import 'package:flutter/material.dart';
import '../../../../core/api/customer_address_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../domain/entities/customer_address.dart';
import 'customer_address_form_screen.dart';
import '../../../../core/network/api_error_messages.dart';

/// Lists the customer's saved delivery addresses (max 5, one default) —
/// backed by `/api/v1/customers/me/addresses`. Doubles as:
/// - the management screen opened from Profile (add/edit/delete/set
///   default), when [selectable] is false (the default), and
/// - a picker opened from checkout ("Chọn địa chỉ nhận hàng"), when
///   [selectable] is true — tapping a row (outside "Sửa"/delete) pops
///   this screen with that [CustomerAddress], mirroring a typical
///   checkout-address picker (radio per row, "Sửa" to edit, a delete
///   button, "+ Thêm địa chỉ mới" at the bottom; just no "set default"
///   action in this mode).
class CustomerAddressesScreen extends StatefulWidget {
  const CustomerAddressesScreen({super.key, this.selectable = false, this.selectedAddressId});

  final bool selectable;
  final String? selectedAddressId;

  @override
  State<CustomerAddressesScreen> createState() => _CustomerAddressesScreenState();
}

class _CustomerAddressesScreenState extends State<CustomerAddressesScreen> {
  static const _maxAddresses = 5;

  final _service = CustomerAddressService();
  List<CustomerAddress> _addresses = [];
  bool _isLoading = true;
  String? _error;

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
      final addresses = await _service.getAll();
      if (!mounted) return;
      setState(() {
        _addresses = addresses;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải địa chỉ.');
        _isLoading = false;
      });
    }
  }

  Future<void> _openForm({CustomerAddress? address}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CustomerAddressFormScreen(address: address)),
    );
    if (saved ?? false) _load();
  }

  Future<void> _setDefault(CustomerAddress address) async {
    try {
      await _service.setDefault(address.id);
      _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể đặt làm địa chỉ mặc định.'))));
    }
  }

  Future<void> _delete(CustomerAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa địa chỉ?'),
        content: Text('Xóa địa chỉ của ${address.receiverName}?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Hủy')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed ?? false) {
      try {
        await _service.delete(address.id);
        _load();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể xóa địa chỉ.'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final selectable = widget.selectable;
    return Scaffold(
      appBar: AppBar(title: Text(selectable ? 'Chọn địa chỉ nhận hàng' : 'Địa chỉ giao hàng')),
      body: _isLoading
          ? const _AddressesSkeleton()
          : _error != null
          ? Center(child: Text(_error!))
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.base),
              children: [
                if (_addresses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Center(child: Text('Bạn chưa có địa chỉ nào được lưu.', style: theme.bodyMedium)),
                  ),
                for (final address in _addresses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      onTap: selectable ? () => Navigator.of(context).pop(address) : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (selectable) ...[
                                Icon(
                                  (widget.selectedAddressId ?? _addresses.firstWhere((a) => a.defaultAddress, orElse: () => _addresses.first).id) == address.id
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  size: 20,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                              ],
                              Expanded(
                                child: Text(
                                  '${address.receiverName} · ${address.receiverPhone}',
                                  style: theme.titleSmall,
                                ),
                              ),
                              TextButton(
                                onPressed: () => _openForm(address: address),
                                child: const Text('Sửa'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.destructive),
                                tooltip: 'Xóa địa chỉ',
                                onPressed: () => _delete(address),
                              ),
                            ],
                          ),
                          Padding(
                            padding: EdgeInsets.only(left: selectable ? 28 : 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: AppSpacing.xs),
                                Text(address.fullAddress, style: theme.bodyMedium),
                                if (address.defaultAddress) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(AppRadius.sm),
                                    ),
                                    child: const Text(
                                      'Mặc định',
                                      style: TextStyle(color: Colors.white, fontSize: AppTypography.xs, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                                if (!selectable && !address.defaultAddress) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed: () => _setDefault(address),
                                      child: const Text('Đặt mặc định'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                if (_addresses.length >= _maxAddresses)
                  Text(
                    'Bạn đã đạt tối đa $_maxAddresses địa chỉ đã lưu.',
                    style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                    textAlign: TextAlign.center,
                  )
                else
                  AppButton(
                    label: 'Thêm địa chỉ mới',
                    variant: AppButtonVariant.outline,
                    icon: const Icon(Icons.add, size: 18),
                    onPressed: () => _openForm(),
                  ),
              ],
            ),
    );
  }
}

/// First-load placeholder: address cards (name · phone + actions on the
/// first line, two lines of address underneath).
class _AddressesSkeleton extends StatelessWidget {
  const _AddressesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải địa chỉ',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          AppSkeleton(width: 170.0 - i * 20, height: 14, borderRadius: 7),
                          const Spacer(),
                          const AppSkeleton(width: 32, height: 14, borderRadius: 7),
                          const SizedBox(width: AppSpacing.base),
                          const AppSkeleton(width: 20, height: 20, borderRadius: 4),
                          const SizedBox(width: 14),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const LinesSkeleton(lines: 2),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
