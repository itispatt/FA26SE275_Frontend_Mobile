import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../core/api/customer_address_service.dart';
import '../../../../core/api/order_service.dart';
import '../../../../core/api/shipping_service.dart';
import '../../../orders/data/models/create_order_dto.dart';
import '../../../orders/domain/entities/shipping_option.dart';
import '../../../profile/domain/entities/customer_address.dart';
import '../../../profile/presentation/pages/customer_addresses_screen.dart';
import '../../domain/entities/cart.dart';
import '../cart_scope.dart';

class CustomerCheckoutScreen extends StatefulWidget {
  const CustomerCheckoutScreen({super.key, this.request});

  /// What to order — the subset ticked on the cart screen, or a single
  /// ad-hoc "Mua ngay" line. `null` only if this route is somehow reached
  /// without one (e.g. a stale deep link); falls back to the full shared
  /// cart so the screen doesn't just show nothing.
  final CheckoutRequest? request;

  @override
  State<CustomerCheckoutScreen> createState() => _CustomerCheckoutScreenState();
}

class _CustomerCheckoutScreenState extends State<CustomerCheckoutScreen> {
  final _orderService = OrderService();
  final _shippingService = ShippingService();
  final _recipientName = TextEditingController();
  final _recipientPhone = TextEditingController();
  final _addressDetail = TextEditingController();
  final _note = TextEditingController();
  String _paymentMethod = 'COD';
  bool _isSubmitting = false;

  List<AddressOption> _cities = [];
  List<AddressOption> _districts = [];
  List<AddressOption> _wards = [];
  AddressOption? _city;
  AddressOption? _district;
  AddressOption? _ward;

  List<CustomerAddress> _savedAddresses = [];
  String? _selectedAddressId;

  List<ShippingRate> _rates = [];
  ShippingRate? _rate;
  bool _isLoadingRates = false;
  String? _rateError;

  @override
  void initState() {
    super.initState();
    _loadCities();
    _recipientName.addListener(_onFormFieldChanged);
    _recipientPhone.addListener(_onFormFieldChanged);
    _addressDetail.addListener(_onFormFieldChanged);
  }

  @override
  void dispose() {
    _recipientName.removeListener(_onFormFieldChanged);
    _recipientPhone.removeListener(_onFormFieldChanged);
    _addressDetail.removeListener(_onFormFieldChanged);
    _recipientName.dispose();
    _recipientPhone.dispose();
    _addressDetail.dispose();
    _note.dispose();
    super.dispose();
  }

  List<CartItem> get _items => widget.request?.items ?? CartScope.of(context).cart.items;
  bool get _isBuyNow => widget.request?.isBuyNow ?? false;

  void _onFormFieldChanged() => setState(() {});

  Future<void> _loadCities() async {
    final cities = await _shippingService.getCities();
    if (!mounted) return;
    setState(() => _cities = cities);
    await _loadSavedAddresses(cities);
  }

  Future<void> _loadSavedAddresses(List<AddressOption> cities) async {
    try {
      final addresses = await CustomerAddressService().getAll();
      if (!mounted) return;
      setState(() => _savedAddresses = addresses);
      if (addresses.isEmpty) return;
      final defaultAddress = addresses.firstWhere((a) => a.defaultAddress, orElse: () => addresses.first);
      await _applyAddress(defaultAddress, cities: cities);
    } catch (_) {
      // No saved address yet, or the lookup failed — leave the form blank
      // for manual entry rather than blocking checkout on it.
    }
  }

  /// Autofills the shipping form from a saved [address] — resolving its
  /// province/district/ward codes against the cascading dropdowns (fetching
  /// each level in turn, same as picking them by hand) and marking it as
  /// the active selection.
  Future<void> _applyAddress(CustomerAddress address, {List<AddressOption>? cities}) async {
    final cityOptions = cities ?? _cities;
    final city = cityOptions.where((c) => c.code == address.provinceCode).firstOrNull;
    if (city == null) return;
    await _onCitySelected(city);
    if (!mounted) return;

    final district = _districts.where((d) => d.code == address.districtCode).firstOrNull;
    if (district != null) {
      await _onDistrictSelected(district);
      if (!mounted) return;
      final ward = _wards.where((w) => w.code == address.wardCode).firstOrNull;
      if (ward != null) _onWardSelected(ward);
    }

    setState(() {
      _selectedAddressId = address.id;
      _recipientName.text = address.receiverName;
      _recipientPhone.text = address.receiverPhone;
      _addressDetail.text = address.addressDetail;
    });
  }

  Future<void> _openAddressPicker() async {
    final picked = await Navigator.of(context).push<CustomerAddress>(
      MaterialPageRoute(
        builder: (_) => CustomerAddressesScreen(selectable: true, selectedAddressId: _selectedAddressId),
      ),
    );
    if (picked != null) {
      await _applyAddress(picked);
    } else {
      // The picker screen itself can add/edit addresses even when nothing
      // was picked to return with — refresh in case the list changed.
      final addresses = await CustomerAddressService().getAll();
      if (mounted) setState(() => _savedAddresses = addresses);
    }
  }

  Future<void> _onCitySelected(AddressOption? city) async {
    setState(() {
      _city = city;
      _district = null;
      _ward = null;
      _districts = [];
      _wards = [];
      _rates = [];
      _rate = null;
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
      _rates = [];
      _rate = null;
    });
    if (district == null) return;
    final wards = await _shippingService.getWards(district.code);
    if (!mounted) return;
    setState(() => _wards = wards);
  }

  void _onWardSelected(AddressOption? ward) {
    setState(() {
      _ward = ward;
      _rates = [];
      _rate = null;
    });
    if (ward != null) _loadRates();
  }

  void _onPaymentMethodChanged(String method) {
    setState(() {
      _paymentMethod = method;
      _rates = [];
      _rate = null;
    });
    if (_ward != null) _loadRates();
  }

  Future<void> _loadRates() async {
    final items = _items;
    final city = _city;
    final district = _district;
    final ward = _ward;
    if (city == null || district == null || ward == null || items.isEmpty) return;

    final itemsWithUnit = items.where((item) => item.unit != null).toList();
    if (itemsWithUnit.length != items.length) {
      setState(() => _rateError = 'Một số sản phẩm trong giỏ hàng thiếu đơn vị tính — hãy xóa và thêm lại.');
      return;
    }

    setState(() {
      _isLoadingRates = true;
      _rateError = null;
    });
    try {
      final rates = await _shippingService.getRates(
        paymentMethod: _paymentMethod,
        provinceCode: city.code,
        districtCode: district.code,
        wardCode: ward.code,
        items: [for (final item in itemsWithUnit) {'productUnitId': item.unit!.id, 'quantity': item.quantity}],
      );
      if (!mounted) return;
      setState(() {
        _rates = rates;
        _rate = rates.isEmpty ? null : rates.first;
        _isLoadingRates = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rateError = 'Không thể tải phí vận chuyển: $e';
        _isLoadingRates = false;
      });
    }
  }

  bool get _canSubmit =>
      !_isSubmitting &&
      _city != null &&
      _district != null &&
      _ward != null &&
      _rate != null &&
      _recipientName.text.trim().isNotEmpty &&
      _recipientPhone.text.trim().isNotEmpty &&
      _addressDetail.text.trim().isNotEmpty;

  Future<void> _confirm() async {
    if (_recipientName.text.trim().isEmpty || _recipientPhone.text.trim().isEmpty || _addressDetail.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tên người nhận, số điện thoại và địa chỉ chi tiết.')));
      return;
    }
    final items = _items;
    final city = _city!;
    final district = _district!;
    final ward = _ward!;
    final rate = _rate!;

    setState(() => _isSubmitting = true);
    final dto = CreateOrderDTO(
      items: [for (final item in items) CreateOrderItemDTO(productUnitId: item.unit!.id, quantity: item.quantity)],
      paymentMethod: _paymentMethod,
      receiverName: _recipientName.text.trim(),
      receiverPhone: _recipientPhone.text.trim(),
      provinceCode: city.code,
      districtCode: district.code,
      wardCode: ward.code,
      addressDetail: _addressDetail.text.trim(),
      fullAddress: '${_addressDetail.text.trim()}, ${ward.name}, ${district.name}, ${city.name}',
      shippingRateId: rate.id,
      note: _note.text.trim(),
    );
    try {
      await _orderService.create(dto);
      if (!mounted) return;
      // A buy-now line was never added to the shared cart, so there's
      // nothing to remove from it; a cart-selection order removes just the
      // lines that were ordered, leaving anything left unchecked in place.
      if (!_isBuyNow) CartScope.of(context).removeItems(items);
      context.go(RoutePaths.customerOrderHistory);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đặt hàng không thành công: $e')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final subtotal = items.fold<double>(0, (sum, item) => sum + item.subtotal);
    final theme = Theme.of(context).textTheme;
    final total = subtotal + (_rate?.totalFee ?? 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Tóm tắt đơn hàng', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text('${item.product.name} x${item.quantity}')),
                        Text('${item.subtotal.toStringAsFixed(0)}₫'),
                      ],
                    ),
                  ),
                const Divider(),
                Row(
                  children: [
                    const Text('Tạm tính'),
                    const Spacer(),
                    Text('${subtotal.toStringAsFixed(0)}₫'),
                  ],
                ),
                Row(
                  children: [
                    const Text('Phí vận chuyển'),
                    const Spacer(),
                    Text(_rate == null ? '—' : '${_rate!.totalFee.toStringAsFixed(0)}₫'),
                  ],
                ),
                Row(
                  children: [
                    const Text('Tổng cộng'),
                    const Spacer(),
                    Text('${total.toStringAsFixed(0)}₫', style: theme.titleMedium?.copyWith(color: AppColors.primary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Thông tin giao hàng', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Builder(
            builder: (context) {
              final selected = _savedAddresses.where((a) => a.id == _selectedAddressId).firstOrNull;
              return AppCard(
                onTap: _openAddressPicker,
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: AppColors.primary),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: selected == null
                          ? Text(
                              _savedAddresses.isEmpty ? 'Chưa có địa chỉ đã lưu' : 'Chọn địa chỉ nhận hàng',
                              style: theme.bodyMedium,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${selected.receiverName} · ${selected.receiverPhone}',
                                  style: theme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(selected.fullAddress, style: theme.bodySmall),
                              ],
                            ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.mutedForeground),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Hoặc chỉnh sửa thông tin giao hàng bên dưới',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _recipientName, label: 'Tên người nhận', hintText: 'Họ và tên'),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _recipientPhone, label: 'Số điện thoại người nhận', keyboardType: TextInputType.phone),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _city,
            decoration: const InputDecoration(labelText: 'Tỉnh/Thành phố'),
            items: [for (final c in _cities) DropdownMenuItem(value: c, child: Text(c.name))],
            onChanged: _onCitySelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _district,
            decoration: const InputDecoration(labelText: 'Quận/Huyện'),
            items: [for (final d in _districts) DropdownMenuItem(value: d, child: Text(d.name))],
            onChanged: _city == null ? null : _onDistrictSelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _ward,
            decoration: const InputDecoration(labelText: 'Phường/Xã'),
            items: [for (final w in _wards) DropdownMenuItem(value: w, child: Text(w.name))],
            onChanged: _district == null ? null : _onWardSelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _addressDetail, label: 'Địa chỉ chi tiết', hintText: 'Tên đường, số nhà'),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _note, label: 'Ghi chú đơn hàng (không bắt buộc)', hintText: 'Ghi chú cho người giao hàng', maxLines: 2),
          const SizedBox(height: AppSpacing.lg),
          Text('Phương thức thanh toán', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          // Values must match the backend's `PaymentMethod` enum exactly
          // (`COD` / `PAYOS` — see `order.enums.PaymentMethod`), not a
          // Vietnamese label, since both `/shipping/rates` and `/orders`
          // deserialize this field straight into that enum and reject
          // anything else with a 400.
          for (final method in const ['COD', 'PAYOS'])
            RadioListTile<String>(
              value: method,
              groupValue: _paymentMethod,
              title: Text(method == 'COD' ? 'Thanh toán khi nhận hàng' : 'Chuyển khoản'),
              onChanged: (value) => _onPaymentMethodChanged(value!),
              contentPadding: EdgeInsets.zero,
            ),
          const SizedBox(height: AppSpacing.lg),
          Text('Phương thức vận chuyển', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (_ward == null)
            Text('Chọn tỉnh/thành, quận/huyện và phường/xã để xem các phương thức vận chuyển.', style: theme.bodySmall)
          else if (_isLoadingRates)
            const Center(child: Padding(padding: EdgeInsets.all(AppSpacing.md), child: CircularProgressIndicator()))
          else if (_rateError != null)
            Text(_rateError!, style: theme.bodySmall?.copyWith(color: AppColors.destructive))
          else if (_rates.isEmpty)
            Text('Không có phương thức vận chuyển nào cho địa chỉ này.', style: theme.bodySmall)
          else
            for (final rate in _rates)
              RadioListTile<ShippingRate>(
                value: rate,
                groupValue: _rate,
                title: Text('${rate.carrierName} — ${rate.service}'),
                subtitle: Text(rate.expected == null ? '${rate.totalFee.toStringAsFixed(0)}₫' : '${rate.expected} · ${rate.totalFee.toStringAsFixed(0)}₫'),
                onChanged: (value) => setState(() => _rate = value),
                contentPadding: EdgeInsets.zero,
              ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: _isSubmitting ? 'Đang đặt hàng…' : 'Xác nhận đặt hàng',
            isLoading: _isSubmitting,
            onPressed: items.isEmpty || !_canSubmit ? null : _confirm,
          ),
        ],
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
