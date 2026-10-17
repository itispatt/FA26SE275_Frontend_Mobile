import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../core/api/order_service.dart';
import '../../../../core/api/shipping_service.dart';
import '../../../orders/data/models/create_order_dto.dart';
import '../../../orders/domain/entities/shipping_option.dart';
import '../cart_scope.dart';

class CustomerCheckoutScreen extends StatefulWidget {
  const CustomerCheckoutScreen({super.key});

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

  void _onFormFieldChanged() => setState(() {});

  Future<void> _loadCities() async {
    final cities = await _shippingService.getCities();
    if (!mounted) return;
    setState(() => _cities = cities);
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
    final cart = CartScope.of(context).cart;
    final city = _city;
    final district = _district;
    final ward = _ward;
    if (city == null || district == null || ward == null || cart.items.isEmpty) return;

    final itemsWithUnit = cart.items.where((item) => item.unit != null).toList();
    if (itemsWithUnit.length != cart.items.length) {
      setState(() => _rateError = 'Some cart items are missing a unit — remove and re-add them.');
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
        _rateError = 'Failed to load shipping rates: $e';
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill in recipient name, phone, and address detail.')));
      return;
    }
    final cart = CartScope.of(context).cart;
    final city = _city!;
    final district = _district!;
    final ward = _ward!;
    final rate = _rate!;

    setState(() => _isSubmitting = true);
    final dto = CreateOrderDTO(
      items: [for (final item in cart.items) CreateOrderItemDTO(productUnitId: item.unit!.id, quantity: item.quantity)],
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
      CartScope.of(context).clear();
      context.go(RoutePaths.customerOrderHistory);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to place order: $e')));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = CartScope.of(context).cart;
    final theme = Theme.of(context).textTheme;
    final total = cart.subtotal + (_rate?.totalFee ?? 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Order summary', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in cart.items)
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
                    const Text('Subtotal'),
                    const Spacer(),
                    Text('${cart.subtotal.toStringAsFixed(0)}₫'),
                  ],
                ),
                Row(
                  children: [
                    const Text('Shipping'),
                    const Spacer(),
                    Text(_rate == null ? '—' : '${_rate!.totalFee.toStringAsFixed(0)}₫'),
                  ],
                ),
                Row(
                  children: [
                    const Text('Total'),
                    const Spacer(),
                    Text('${total.toStringAsFixed(0)}₫', style: theme.titleMedium?.copyWith(color: AppColors.primary)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Shipping details', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _recipientName, label: 'Recipient name', hintText: 'Full name'),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _recipientPhone, label: 'Recipient phone', keyboardType: TextInputType.phone),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _city,
            decoration: const InputDecoration(labelText: 'Province/City'),
            items: [for (final c in _cities) DropdownMenuItem(value: c, child: Text(c.name))],
            onChanged: _onCitySelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _district,
            decoration: const InputDecoration(labelText: 'District'),
            items: [for (final d in _districts) DropdownMenuItem(value: d, child: Text(d.name))],
            onChanged: _city == null ? null : _onDistrictSelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<AddressOption>(
            initialValue: _ward,
            decoration: const InputDecoration(labelText: 'Ward'),
            items: [for (final w in _wards) DropdownMenuItem(value: w, child: Text(w.name))],
            onChanged: _district == null ? null : _onWardSelected,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _addressDetail, label: 'Address detail', hintText: 'Street, house number'),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _note, label: 'Order note (optional)', hintText: 'Note for the delivery person', maxLines: 2),
          const SizedBox(height: AppSpacing.lg),
          Text('Payment method', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final method in const ['COD', 'PAYOS'])
            RadioListTile<String>(
              value: method,
              groupValue: _paymentMethod,
              title: Text(method == 'COD' ? 'Cash on delivery' : 'PayOS'),
              onChanged: (value) => _onPaymentMethodChanged(value!),
              contentPadding: EdgeInsets.zero,
            ),
          const SizedBox(height: AppSpacing.lg),
          Text('Shipping method', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          if (_ward == null)
            Text('Select province, district, and ward to see shipping options.', style: theme.bodySmall)
          else if (_isLoadingRates)
            const Center(child: Padding(padding: EdgeInsets.all(AppSpacing.md), child: CircularProgressIndicator()))
          else if (_rateError != null)
            Text(_rateError!, style: theme.bodySmall?.copyWith(color: AppColors.destructive))
          else if (_rates.isEmpty)
            Text('No shipping options available for this address.', style: theme.bodySmall)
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
            label: _isSubmitting ? 'Placing order…' : 'Confirm order',
            isLoading: _isSubmitting,
            onPressed: cart.items.isEmpty || !_canSubmit ? null : _confirm,
          ),
        ],
      ),
    );
  }
}
