import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/network/api_error.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/line_price_breakdown.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../core/api/customer_address_service.dart';
import '../../../../core/api/order_service.dart';
import '../../../../core/api/payment_service.dart';
import '../../../../core/api/shipping_service.dart';
import '../../../../core/api/voucher_service.dart';
import '../../../orders/data/models/create_order_dto.dart';
import '../../../orders/domain/entities/order.dart';
import '../../../orders/domain/entities/shipping_option.dart';
import '../../../payments/presentation/pages/payos_checkout_screen.dart';
import '../../../profile/domain/entities/customer_address.dart';
import '../../../profile/presentation/pages/customer_addresses_screen.dart';
import '../../../vouchers/presentation/voucher_format.dart';
import '../../data/datasources/checkout_pricing_controller.dart';
import '../../domain/entities/cart.dart';
import '../cart_scope.dart';
import '../widgets/voucher_picker_sheet.dart';
import '../../../../core/utils/currency_utils.dart';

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
  final _paymentService = PaymentService();
  final _voucherService = VoucherService();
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
  String? _addressError;

  /// Bumped whenever the rate inputs change (address, payment method), so a
  /// slow `/shipping/rates` reply for the old inputs can't overwrite the
  /// reply for the new ones — COD and PAYOS can quote different rates.
  int _ratesSeq = 0;

  /// Voucher + expected points. Built once in [didChangeDependencies] because
  /// the order lines can come from `CartScope`, which needs a context.
  CheckoutPricingController? _pricing;

  @override
  void initState() {
    super.initState();
    _loadCities();
    _recipientName.addListener(_onFormFieldChanged);
    _recipientPhone.addListener(_onFormFieldChanged);
    _addressDetail.addListener(_onFormFieldChanged);
    _note.addListener(_onFormFieldChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pricing != null) return;
    final items = _items;
    // A line without a unit can't be priced (the backend needs a
    // productUnitId); the screen already tells the customer to re-add it.
    final lines = items.every((item) => item.unit != null)
        ? [
            for (final item in items)
              CreateOrderItemDTO(
                productUnitId: item.unit!.id,
                quantity: item.quantity,
              ),
          ]
        : <CreateOrderItemDTO>[];
    _pricing =
        CheckoutPricingController(
            items: lines,
            voucherService: _voucherService,
            orderService: _orderService,
          )
          ..addListener(_onFormFieldChanged)
          ..loadPoints();
  }

  @override
  void dispose() {
    _pricing?.removeListener(_onFormFieldChanged);
    _pricing?.dispose();
    _recipientName.removeListener(_onFormFieldChanged);
    _recipientPhone.removeListener(_onFormFieldChanged);
    _addressDetail.removeListener(_onFormFieldChanged);
    _note.removeListener(_onFormFieldChanged);
    _recipientName.dispose();
    _recipientPhone.dispose();
    _addressDetail.dispose();
    _note.dispose();
    super.dispose();
  }

  List<CartItem> get _items =>
      widget.request?.items ?? CartScope.of(context).cart.items;
  bool get _isBuyNow => widget.request?.isBuyNow ?? false;

  void _onFormFieldChanged() => setState(() {});

  Future<void> _loadCities() async {
    try {
      final cities = await _shippingService.getCities();
      if (!mounted) return;
      setState(() {
        _cities = cities;
        _addressError = null;
      });
      await _loadSavedAddresses(cities);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _addressError = apiErrorMessage(
          e,
          fallback: 'Không tải được danh sách tỉnh/thành phố.',
        ),
      );
    }
  }

  /// Forgets the quoted rates and invalidates any `/shipping/rates` request
  /// still in flight. Call inside `setState` whenever an input of the quote
  /// (address, payment method) changes.
  void _resetRates() {
    _ratesSeq++;
    _rates = [];
    _rate = null;
    _rateError = null;
    _isLoadingRates = false;
  }

  Future<void> _loadSavedAddresses(List<AddressOption> cities) async {
    try {
      final addresses = await CustomerAddressService().getAll();
      if (!mounted) return;
      setState(() => _savedAddresses = addresses);
      if (addresses.isEmpty) return;
      final defaultAddress = addresses.firstWhere(
        (a) => a.defaultAddress,
        orElse: () => addresses.first,
      );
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
  Future<void> _applyAddress(
    CustomerAddress address, {
    List<AddressOption>? cities,
  }) async {
    final cityOptions = cities ?? _cities;
    final city = cityOptions
        .where((c) => c.code == address.provinceCode)
        .firstOrNull;
    if (city == null) return;
    await _onCitySelected(city);
    if (!mounted) return;

    final district = _districts
        .where((d) => d.code == address.districtCode)
        .firstOrNull;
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
      _autofilled = _shippingFormState();
    });
  }

  /// The shipping form as last filled from a saved address; the empty form
  /// until then. Anything different from it was entered by hand.
  String _autofilled = ['', '', '', null, null, null].join('|');

  String _shippingFormState() => [
        _recipientName.text,
        _recipientPhone.text,
        _addressDetail.text,
        _city?.code,
        _district?.code,
        _ward?.code,
      ].join('|');

  bool get _hasTypedInput => _note.text.trim().isNotEmpty || _shippingFormState() != _autofilled;

  Future<void> _handleBack() async {
    if (_isSubmitting) return;
    final discard = await confirmDiscard(
      context,
      title: 'Rời trang thanh toán?',
      message: 'Thông tin giao hàng và ghi chú bạn vừa nhập sẽ không được lưu.',
    );
    if (discard && mounted) Navigator.of(context).pop();
  }

  Future<void> _openAddressPicker() async {
    final picked = await Navigator.of(context).push<CustomerAddress>(
      MaterialPageRoute(
        builder: (_) => CustomerAddressesScreen(
          selectable: true,
          selectedAddressId: _selectedAddressId,
        ),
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
      _resetRates();
    });
    if (city == null) return;
    try {
      final districts = await _shippingService.getDistricts(city.code);
      if (!mounted || _city != city) return;
      setState(() {
        _districts = districts;
        _addressError = null;
      });
    } catch (e) {
      if (!mounted || _city != city) return;
      setState(
        () => _addressError = apiErrorMessage(
          e,
          fallback: 'Không tải được danh sách quận/huyện.',
        ),
      );
    }
  }

  Future<void> _onDistrictSelected(AddressOption? district) async {
    setState(() {
      _district = district;
      _ward = null;
      _wards = [];
      _resetRates();
    });
    if (district == null) return;
    try {
      final wards = await _shippingService.getWards(district.code);
      if (!mounted || _district != district) return;
      setState(() {
        _wards = wards;
        _addressError = null;
      });
    } catch (e) {
      if (!mounted || _district != district) return;
      setState(
        () => _addressError = apiErrorMessage(
          e,
          fallback: 'Không tải được danh sách phường/xã.',
        ),
      );
    }
  }

  void _onWardSelected(AddressOption? ward) {
    setState(() {
      _ward = ward;
      _resetRates();
    });
    if (ward != null) _loadRates();
  }

  void _onPaymentMethodChanged(String method) {
    setState(() {
      _paymentMethod = method;
      _resetRates();
    });
    if (_ward != null) _loadRates();
  }

  Future<void> _loadRates() async {
    final items = _items;
    final city = _city;
    final district = _district;
    final ward = _ward;
    if (city == null || district == null || ward == null || items.isEmpty)
      return;

    final itemsWithUnit = items.where((item) => item.unit != null).toList();
    if (itemsWithUnit.length != items.length) {
      setState(() {
        _isLoadingRates = false;
        _rateError =
            'Một số sản phẩm trong giỏ hàng thiếu đơn vị tính — hãy xóa và thêm lại.';
      });
      return;
    }

    final seq = ++_ratesSeq;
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
        items: [
          for (final item in itemsWithUnit)
            {'productUnitId': item.unit!.id, 'quantity': item.quantity},
        ],
      );
      if (!mounted || seq != _ratesSeq) return;
      setState(() {
        _rates = rates;
        _rate = rates.isEmpty ? null : rates.first;
        _isLoadingRates = false;
      });
    } catch (e) {
      if (!mounted || seq != _ratesSeq) return;
      setState(() {
        _rateError = apiErrorMessage(
          e,
          fallback: 'Không thể tải phí vận chuyển.',
        );
        _isLoadingRates = false;
      });
    }
  }

  bool get _canSubmit =>
      !_isSubmitting &&
      !(_pricing?.isApplying ?? false) &&
      _city != null &&
      _district != null &&
      _ward != null &&
      _rate != null &&
      _recipientName.text.trim().isNotEmpty &&
      _recipientPhone.text.trim().isNotEmpty &&
      _addressDetail.text.trim().isNotEmpty;

  Future<void> _confirm() async {
    if (_recipientName.text.trim().isEmpty ||
        _recipientPhone.text.trim().isEmpty ||
        _addressDetail.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng nhập tên người nhận, số điện thoại và địa chỉ chi tiết.',
          ),
        ),
      );
      return;
    }
    final items = _items;
    final city = _city!;
    final district = _district!;
    final ward = _ward!;
    final rate = _rate!;

    setState(() => _isSubmitting = true);
    final dto = CreateOrderDTO(
      items: [
        for (final item in items)
          CreateOrderItemDTO(
            productUnitId: item.unit!.id,
            quantity: item.quantity,
          ),
      ],
      paymentMethod: _paymentMethod,
      receiverName: _recipientName.text.trim(),
      receiverPhone: _recipientPhone.text.trim(),
      provinceCode: city.code,
      districtCode: district.code,
      wardCode: ward.code,
      addressDetail: _addressDetail.text.trim(),
      fullAddress:
          '${_addressDetail.text.trim()}, ${ward.name}, ${district.name}, ${city.name}',
      shippingRateId: rate.id,
      note: _note.text.trim(),
      // Only a voucher the backend validated is ever sent; none -> omitted.
      voucherCode: _pricing?.voucherCode,
    );
    try {
      final order = await _orderService.create(dto);
      if (!mounted) return;
      // A buy-now line was never added to the shared cart, so there's
      // nothing to remove from it; a cart-selection order removes just the
      // lines that were ordered, leaving anything left unchecked in place.
      if (!_isBuyNow) CartScope.of(context).removeItems(items);
      await _finishOrder(order);
    } catch (e) {
      if (!mounted) return;
      _handleCreateError(e);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// `POST /orders` was rejected, so no order exists and the form is kept as
  /// is. A voucher-caused rejection (ran out, expired, limit reached since it
  /// was validated) also drops the voucher so the next attempt omits it.
  static const _stockChangedCodes = {
    'EXPIRY_DISCOUNT_STOCK_CHANGED',
    'INSUFFICIENT_STOCK',
    'PRODUCT_DISCONTINUED',
    'COMBO_REQUIREMENTS_INCOMPLETE',
  };

  void _handleCreateError(Object error) {
    var message = apiErrorMessage(
      error,
      fallback: 'Không thể đặt hàng, vui lòng thử lại.',
    );
    if (isVoucherError(error)) {
      message =
          '$message Mã giảm giá đã được bỏ và đơn hàng chưa được tạo. Bạn có thể chọn mã khác hoặc đặt lại không dùng mã.';
      unawaited(_pricing?.removeVoucher());
    } else if (_stockChangedCodes.contains(backendErrorCode(error))) {
      // Stock (the near-expiry part, or a whole line) moved since these lines
      // were priced. Every amount here is now stale, so go back to the screen
      // that can show the new ones: the cart, or the product for a buy-now.
      message = '$message Đơn chưa được tạo. Hãy kiểm tra lại giỏ hàng rồi đặt lại.';
      if (!_isBuyNow) unawaited(CartScope.of(context).refresh());
      if (context.canPop()) context.pop(CheckoutResult.pricesChanged);
    } else if (backendErrorCode(error) == 'SHIPPING_RATE_NOT_FOUND') {
      // The quoted rate is gone — quote again so the customer re-picks.
      setState(_resetRates);
      _loadRates();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }

  /// The order exists from here on: nothing below may be reported as
  /// "order failed". PAYOS opens the payment page first; either way the
  /// customer lands on the new order's detail screen, which shows the real
  /// status — and a "pay again" path if the link couldn't be opened.
  Future<void> _finishOrder(Order order) async {
    final messenger = ScaffoldMessenger.of(context);
    String? notice;
    if (_paymentMethod == 'PAYOS') {
      try {
        final link = await _paymentService.createPayosLink(order.id);
        if (!mounted) return;
        if (!link.isAlreadyPaid) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) =>
                  PayosCheckoutScreen(checkoutUrl: link.checkoutUrl!),
            ),
          );
        }
      } catch (e) {
        notice =
            'Đơn hàng đã được tạo nhưng chưa mở được trang thanh toán: '
            '${apiErrorMessage(e, fallback: 'vui lòng thử lại.')} Bạn có thể thanh toán lại trong chi tiết đơn hàng.';
      }
    }
    if (!mounted) return;
    // Home first, then push: Back from the new order goes Home instead of
    // walking through history and the (now stale) cart and out of the app.
    final router = GoRouter.of(context);
    router.go(RoutePaths.customerHome);
    router.push(RoutePaths.customerOrderDetail, extra: order.id);
    if (notice != null)
      messenger.showSnackBar(
        SnackBar(content: Text(notice), duration: const Duration(seconds: 6)),
      );
  }

  Future<void> _openVoucherSheet(double subtotal) {
    final pricing = _pricing!;
    return showVoucherPickerSheet(
      context,
      loadVouchers: (page) => _voucherService.getAvailable(page: page),
      appliedCode: pricing.voucherCode,
      subtotal: subtotal,
      onApply: pricing.applyVoucher,
      onRemove: pricing.removeVoucher,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final subtotal = items.fold<double>(0, (sum, item) => sum + item.subtotal);
    final theme = Theme.of(context).textTheme;
    final pricing = _pricing!;
    final total = checkoutTotal(
      subtotal: subtotal,
      voucherDiscount: pricing.voucherDiscount,
      shippingFee: _rate?.totalFee ?? 0,
    );

    return PopScope(
      // Leaving mid-request would skip the cart cleanup and PayOS step while
      // the order is still created.
      canPop: !_isSubmitting && !_hasTypedInput,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Thanh toán')),
        body: ListView(
          // + bottom system inset: this route sits outside the tab shell, so
          // nothing else keeps the last button clear of the gesture bar.
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Text('Thông tin giao hàng', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Builder(
              builder: (context) {
                final selected = _savedAddresses
                    .where((a) => a.id == _selectedAddressId)
                    .firstOrNull;
                return AppCard(
                  onTap: _openAddressPicker,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: selected == null
                            ? Text(
                                _savedAddresses.isEmpty
                                    ? 'Chưa có địa chỉ đã lưu'
                                    : 'Chọn địa chỉ nhận hàng',
                                style: theme.bodyMedium,
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${selected.receiverName} · ${selected.receiverPhone}',
                                    style: theme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    selected.fullAddress,
                                    style: theme.bodySmall,
                                  ),
                                ],
                              ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.mutedForeground,
                      ),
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
            AppInput(
              controller: _recipientName,
              label: 'Tên người nhận',
              hintText: 'Nguyễn Văn A',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInput(
              controller: _recipientPhone,
              label: 'Số điện thoại người nhận',
              hintText: '0901234567',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_addressError != null) ...[
              Text(
                _addressError!,
                style: theme.bodySmall?.copyWith(color: AppColors.destructive),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            const AppFieldLabel('Tỉnh/Thành phố'),
            DropdownButtonFormField<AddressOption>(
              initialValue: _city,
              isExpanded: true,
              hint: const Text('Chọn tỉnh/thành phố'),
              items: [
                for (final c in _cities)
                  DropdownMenuItem(value: c, child: Text(c.name)),
              ],
              onChanged: _onCitySelected,
            ),
            const SizedBox(height: AppSpacing.sm),
            const AppFieldLabel('Quận/Huyện'),
            DropdownButtonFormField<AddressOption>(
              initialValue: _district,
              isExpanded: true,
              hint: const Text('Chọn quận/huyện'),
              items: [
                for (final d in _districts)
                  DropdownMenuItem(value: d, child: Text(d.name)),
              ],
              onChanged: _city == null ? null : _onDistrictSelected,
            ),
            const SizedBox(height: AppSpacing.sm),
            const AppFieldLabel('Phường/Xã'),
            DropdownButtonFormField<AddressOption>(
              initialValue: _ward,
              isExpanded: true,
              hint: const Text('Chọn phường/xã'),
              items: [
                for (final w in _wards)
                  DropdownMenuItem(value: w, child: Text(w.name)),
              ],
              onChanged: _district == null ? null : _onWardSelected,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInput(
              controller: _addressDetail,
              label: 'Địa chỉ chi tiết',
              hintText: 'Ví dụ: 12 Nguyễn Huệ',
            ),
            const SizedBox(height: AppSpacing.sm),
            AppInput(
              controller: _note,
              label: 'Ghi chú đơn hàng',
              isOptional: true,
              hintText: 'Ví dụ: Giao giờ hành chính',
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Phương thức vận chuyển', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (_ward == null)
              Text(
                'Chọn tỉnh/thành, quận/huyện và phường/xã để xem các phương thức vận chuyển.',
                style: theme.bodySmall,
              )
            else if (_isLoadingRates)
              const _ShippingRatesSkeleton()
            else if (_rateError != null)
              Text(
                _rateError!,
                style: theme.bodySmall?.copyWith(color: AppColors.destructive),
              )
            else if (_rates.isEmpty)
              Text(
                'Không có phương thức vận chuyển nào cho địa chỉ này.',
                style: theme.bodySmall,
              )
            else
              for (final rate in _rates)
                RadioListTile<ShippingRate>(
                  value: rate,
                  groupValue: _rate,
                  title: Text('${rate.carrierName} — ${rate.service}'),
                  subtitle: Text(
                    rate.expected == null
                        ? formatVnd(rate.totalFee)
                        : '${rate.expected} · ${formatVnd(rate.totalFee)}',
                  ),
                  onChanged: (value) => setState(() => _rate = value),
                  contentPadding: EdgeInsets.zero,
                ),
            const SizedBox(height: AppSpacing.lg),
            Text('Mã giảm giá', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            _buildVoucherCard(
              pricing,
              theme,
              subtotal,
              enabled: items.isNotEmpty && !_isSubmitting,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Tóm tắt đơn hàng', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in items.indexed) ...[
                    if (index > 0) const Divider(),
                    Text(item.product.name, style: theme.titleSmall),
                    LinePriceBreakdown(pricing: item.pricing, unitName: item.unit?.name ?? ''),
                  ],
                  const Divider(),
                  Row(
                    children: [
                      const Text('Tạm tính'),
                      const Spacer(),
                      Text(formatVnd(subtotal)),
                    ],
                  ),
                  if (pricing.hasVoucher)
                    Row(
                      children: [
                        Expanded(
                          child: Text('Giảm giá (${pricing.voucherCode})'),
                        ),
                        Text(
                          '-${formatDong(pricing.voucherDiscount)}',
                          style: const TextStyle(color: AppColors.success),
                        ),
                      ],
                    ),
                  Row(
                    children: [
                      const Text('Phí vận chuyển'),
                      const Spacer(),
                      Text(
                        _rate == null
                            ? '—'
                            : formatVnd(_rate!.totalFee),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text('Tổng cộng', style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(
                        formatVnd(total),
                        style: theme.titleMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Số tiền cuối cùng do hệ thống xác nhận khi đặt hàng.',
                    style: theme.bodySmall?.copyWith(
                      color: AppColors.mutedForeground,
                    ),
                  ),
                  ..._buildPointsLines(pricing, theme),
                ],
              ),
            ),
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
                title: Text(
                  method == 'COD' ? 'Thanh toán khi nhận hàng' : 'Chuyển khoản',
                ),
                onChanged: (value) => _onPaymentMethodChanged(value!),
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
      ),
    );
  }

  /// Applied voucher, or the entry point to pick/enter one. The discount shown
  /// is the backend's `/vouchers/validate` estimate; the order that gets
  /// created reports the real `voucherDiscountAmount`.
  Widget _buildVoucherCard(
    CheckoutPricingController pricing,
    TextTheme theme,
    double subtotal, {
    required bool enabled,
  }) {
    final voucher = pricing.voucher;
    return AppCard(
      onTap: enabled ? () => _openVoucherSheet(subtotal) : null,
      child: Row(
        children: [
          const Icon(Icons.local_offer_outlined, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: voucher == null
                ? Text('Chọn hoặc nhập mã giảm giá', style: theme.bodyMedium)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        voucher.code,
                        style: theme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Giảm ${formatDong(voucher.discountAmount)} (ước tính)',
                        style: theme.bodySmall?.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
          ),
          if (voucher == null)
            const Icon(Icons.chevron_right, color: AppColors.mutedForeground)
          else
            TextButton(
              onPressed: enabled ? pricing.removeVoucher : null,
              child: const Text('Bỏ mã'),
            ),
        ],
      ),
    );
  }

  /// "Điểm dự kiến" lines for the summary card. The numbers are the backend's
  /// `expectedPoints` — nothing is calculated here — and the caption says
  /// they are expected, not earned: points are credited once the order is
  /// delivered. Shown even at 0 (a voucher can cover the whole goods total).
  List<Widget> _buildPointsLines(
    CheckoutPricingController pricing,
    TextTheme theme,
  ) {
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    if (pricing.isLoadingPoints) {
      return [
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Text('Điểm dự kiến'),
            const Spacer(),
            Text('Đang tính…', style: muted),
          ],
        ),
      ];
    }
    final points = pricing.points;
    if (points != null) {
      return [
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            const Text('Điểm dự kiến'),
            const Spacer(),
            Text(
              '+${points.expectedPoints} điểm',
              style: theme.bodyMedium?.copyWith(
                color: AppColors.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Text(
          'Tính trên ${formatDong(points.pointBase)}, chưa gồm phí vận chuyển. Điểm chỉ được cộng khi đơn giao thành công.',
          style: muted,
        ),
      ];
    }
    if (pricing.pointsFailed) {
      return [
        const SizedBox(height: AppSpacing.sm),
        Text('Chưa tính được điểm dự kiến cho đơn này.', style: muted),
      ];
    }
    return const [];
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

/// Placeholder for the shipping options while `/shipping/rates` loads: two
/// rows shaped like the `RadioListTile`s (radio dot, carrier — service,
/// ETA · fee).
class _ShippingRatesSkeleton extends StatelessWidget {
  const _ShippingRatesSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải phương thức vận chuyển',
      liveRegion: true,
      child: Column(
        children: [
          for (final width in const [180.0, 150.0])
            SizedBox(
              height: 72,
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: AppSkeleton.circle(size: 20),
                  ),
                  const SizedBox(width: AppSpacing.base),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSkeleton(width: width, height: 14, borderRadius: 7),
                      const SizedBox(height: 8),
                      const AppSkeleton(width: 110, height: 12, borderRadius: 6),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
