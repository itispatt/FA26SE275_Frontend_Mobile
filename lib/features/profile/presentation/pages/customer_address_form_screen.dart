import 'package:flutter/material.dart';
import '../../../../core/api/customer_address_service.dart';
import '../../../../core/api/shipping_service.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../orders/domain/entities/shipping_option.dart';
import '../../data/models/customer_address_dto.dart';
import '../../domain/entities/customer_address.dart';
import '../../../../core/network/api_error_messages.dart';

/// Add/edit a saved delivery address. Pops with `true` on success so the
/// list screen knows to reload.
class CustomerAddressFormScreen extends StatefulWidget {
  const CustomerAddressFormScreen({super.key, this.address});

  /// `null` creates a new address; otherwise edits this one.
  final CustomerAddress? address;

  @override
  State<CustomerAddressFormScreen> createState() => _CustomerAddressFormScreenState();
}

class _CustomerAddressFormScreenState extends State<CustomerAddressFormScreen> {
  final _addressService = CustomerAddressService();
  final _shippingService = ShippingService();
  final _receiverName = TextEditingController();
  final _receiverPhone = TextEditingController();
  final _addressDetail = TextEditingController();

  List<AddressOption> _cities = [];
  List<AddressOption> _districts = [];
  List<AddressOption> _wards = [];
  AddressOption? _city;
  AddressOption? _district;
  AddressOption? _ward;
  bool _defaultAddress = false;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  /// Form contents once loaded; null while loading (nothing to lose yet).
  String? _snapshot;

  String _formState() => [
        _receiverName.text,
        _receiverPhone.text,
        _addressDetail.text,
        _city?.code,
        _district?.code,
        _ward?.code,
        _defaultAddress,
      ].join('|');

  bool get _isDirty => _snapshot != null && _formState() != _snapshot;

  Future<void> _handleBack() async {
    if (_isSaving) return;
    final discard = await confirmDiscard(
      context,
      title: 'Bỏ thay đổi?',
      message: 'Địa chỉ bạn đang nhập sẽ không được lưu.',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  void initState() {
    super.initState();
    final address = widget.address;
    if (address != null) {
      _receiverName.text = address.receiverName;
      _receiverPhone.text = address.receiverPhone;
      _addressDetail.text = address.addressDetail;
      _defaultAddress = address.defaultAddress;
    }
    _load();
  }

  @override
  void dispose() {
    _receiverName.dispose();
    _receiverPhone.dispose();
    _addressDetail.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cities = await _shippingService.getCities();
    if (!mounted) return;
    setState(() => _cities = cities);

    final address = widget.address;
    if (address == null) {
      setState(() {
        _isLoading = false;
        _snapshot = _formState();
      });
      return;
    }
    final city = cities.where((c) => c.code == address.provinceCode).firstOrNull;
    if (city != null) {
      final districts = await _shippingService.getDistricts(city.code);
      if (!mounted) return;
      final district = districts.where((d) => d.code == address.districtCode).firstOrNull;
      List<AddressOption> wards = [];
      AddressOption? ward;
      if (district != null) {
        wards = await _shippingService.getWards(district.code);
        if (!mounted) return;
        ward = wards.where((w) => w.code == address.wardCode).firstOrNull;
      }
      setState(() {
        _city = city;
        _districts = districts;
        _district = district;
        _wards = wards;
        _ward = ward;
      });
    }
    setState(() {
      _isLoading = false;
      _snapshot = _formState();
    });
  }

  Future<void> _onCitySelected(AddressOption? city) async {
    setState(() {
      _city = city;
      _district = null;
      _ward = null;
      _districts = [];
      _wards = [];
    });
    if (city == null) return;
    final districts = await _shippingService.getDistricts(city.code);
    if (!mounted) return;
    setState(() => _districts = districts);
  }

  Future<void> _onDistrictSelected(AddressOption? district) async {
    setState(() {
      _district = district;
      _ward = null;
      _wards = [];
    });
    if (district == null) return;
    final wards = await _shippingService.getWards(district.code);
    if (!mounted) return;
    setState(() => _wards = wards);
  }

  bool get _canSave =>
      !_isSaving &&
      _receiverName.text.trim().isNotEmpty &&
      _receiverPhone.text.trim().isNotEmpty &&
      _city != null &&
      _district != null &&
      _ward != null &&
      _addressDetail.text.trim().isNotEmpty;

  Future<void> _save() async {
    final city = _city!;
    final district = _district!;
    final ward = _ward!;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final dto = CustomerAddressDTO(
      receiverName: _receiverName.text.trim(),
      receiverPhone: _receiverPhone.text.trim(),
      provinceCode: city.code,
      districtCode: district.code,
      wardCode: ward.code,
      addressDetail: _addressDetail.text.trim(),
      fullAddress: '${_addressDetail.text.trim()}, ${ward.name}, ${district.name}, ${city.name}',
      defaultAddress: _defaultAddress,
    );
    try {
      final existing = widget.address;
      if (existing == null) {
        await _addressService.create(dto);
      } else {
        await _addressService.update(existing.id, dto);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể lưu địa chỉ.');
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.address != null;
    return PopScope(
      canPop: !_isDirty && !_isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(isEditing ? 'Sửa địa chỉ' : 'Thêm địa chỉ mới')),
        body: _isLoading
            ? const _AddressFormSkeleton()
            : ListView(
                // + bottom system inset: this route sits outside the tab
                // shell, so nothing else keeps "Lưu" clear of the gesture bar.
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.base + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  AppInput(
                    controller: _receiverName,
                    label: 'Tên người nhận',
                    hintText: 'Nguyễn Văn A',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppInput(
                    controller: _receiverPhone,
                    label: 'Số điện thoại',
                    hintText: '0901234567',
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const AppFieldLabel('Tỉnh/Thành phố'),
                  DropdownButtonFormField<AddressOption>(
                    initialValue: _city,
                    isExpanded: true,
                    hint: const Text('Chọn tỉnh/thành phố'),
                    items: [for (final c in _cities) DropdownMenuItem(value: c, child: Text(c.name))],
                    onChanged: _onCitySelected,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const AppFieldLabel('Quận/Huyện'),
                  DropdownButtonFormField<AddressOption>(
                    initialValue: _district,
                    isExpanded: true,
                    hint: const Text('Chọn quận/huyện'),
                    items: [for (final d in _districts) DropdownMenuItem(value: d, child: Text(d.name))],
                    onChanged: _city == null ? null : _onDistrictSelected,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const AppFieldLabel('Phường/Xã'),
                  DropdownButtonFormField<AddressOption>(
                    initialValue: _ward,
                    isExpanded: true,
                    hint: const Text('Chọn phường/xã'),
                    items: [for (final w in _wards) DropdownMenuItem(value: w, child: Text(w.name))],
                    onChanged: _district == null ? null : (w) => setState(() => _ward = w),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppInput(
                    controller: _addressDetail,
                    label: 'Địa chỉ chi tiết',
                    hintText: 'Ví dụ: 12 Nguyễn Huệ',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đặt làm địa chỉ mặc định'),
                    value: _defaultAddress,
                    onChanged: (value) => setState(() => _defaultAddress = value),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: _isSaving ? 'Đang lưu…' : 'Lưu địa chỉ',
                    isLoading: _isSaving,
                    onPressed: _canSave ? _save : null,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Placeholder while the form loads (address lists / the saved address):
/// name + phone inputs, three dropdowns, detail input, default switch and
/// the save button — same order and spacing as the real form.
class _AddressFormSkeleton extends StatelessWidget {
  const _AddressFormSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải biểu mẫu địa chỉ',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        children: const [
          FormFieldSkeleton(labelWidth: 104),
          SizedBox(height: AppSpacing.sm),
          FormFieldSkeleton(labelWidth: 96),
          SizedBox(height: AppSpacing.sm),
          FormFieldSkeleton(labelWidth: 96),
          SizedBox(height: AppSpacing.sm),
          FormFieldSkeleton(labelWidth: 96),
          SizedBox(height: AppSpacing.sm),
          FormFieldSkeleton(labelWidth: 96),
          SizedBox(height: AppSpacing.sm),
          FormFieldSkeleton(labelWidth: 112),
          SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 56,
            child: Row(
              children: [
                AppSkeleton(width: 180, height: 14, borderRadius: 7),
                Spacer(),
                AppSkeleton(width: 52, height: 32, borderRadius: AppRadius.full),
              ],
            ),
          ),
          SizedBox(height: AppSpacing.lg),
          AppSkeleton(height: 44, borderRadius: AppRadius.md),
        ],
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
