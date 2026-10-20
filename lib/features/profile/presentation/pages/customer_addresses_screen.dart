import 'package:flutter/material.dart';
import '../../../../core/api/customer_address_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/customer_address.dart';
import 'customer_address_form_screen.dart';

/// Lists the customer's saved delivery addresses (max 5, one default) and
/// lets them add/edit/delete and switch the default — backed by
/// `/api/v1/customers/me/addresses`.
class CustomerAddressesScreen extends StatefulWidget {
  const CustomerAddressesScreen({super.key});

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
        _error = 'Không thể tải địa chỉ: $e';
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể đặt làm mặc định: $e')));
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể xóa địa chỉ: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Địa chỉ giao hàng')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${address.receiverName} · ${address.receiverPhone}',
                                  style: theme.titleSmall,
                                ),
                              ),
                              if (address.defaultAddress)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                  ),
                                  child: const Text(
                                    'Mặc định',
                                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(address.fullAddress, style: theme.bodyMedium),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              if (!address.defaultAddress)
                                TextButton(onPressed: () => _setDefault(address), child: const Text('Đặt mặc định')),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _openForm(address: address),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.destructive),
                                onPressed: () => _delete(address),
                              ),
                            ],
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
