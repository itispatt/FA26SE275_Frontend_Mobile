/// A Goship city/district/ward option (`GET /api/v1/shipping/{cities,
/// .../districts,.../wards}`) — only ever used to populate the checkout
/// address pickers, never independently paginated, so it stays a bare class.
class AddressOption {
  const AddressOption({required this.code, required this.name});

  final String code;
  final String name;
}

/// A shipping-carrier quote for the current cart + address
/// (`POST /api/v1/shipping/rates`), picked once at checkout — never fetched
/// or displayed outside that flow, so it stays a bare class too.
class ShippingRate {
  const ShippingRate({
    required this.id,
    required this.carrierName,
    required this.service,
    required this.totalFee,
    this.carrierLogo,
    this.expected,
    this.codFee = 0,
    this.shippingFee = 0,
  });

  final String id;
  final String carrierName;
  final String? carrierLogo;
  final String service;
  final String? expected;
  final double codFee;
  final double totalFee;
  final double shippingFee;
}
