/// A customer's saved delivery address — `/api/v1/customers/me/addresses`
/// (`CustomerAddressResponse` on the backend). A customer may hold up to 5,
/// exactly one of which is [defaultAddress]; [fullAddress] is the backend's
/// own pre-joined "detail, ward, district, province" display string, so the
/// province/district/ward names aren't fetched separately here.
class CustomerAddress {
  const CustomerAddress({
    required this.id,
    required this.receiverName,
    required this.receiverPhone,
    required this.provinceCode,
    required this.districtCode,
    required this.wardCode,
    required this.addressDetail,
    required this.fullAddress,
    required this.defaultAddress,
  });

  final String id;
  final String receiverName;
  final String receiverPhone;
  final String provinceCode;
  final String districtCode;
  final String wardCode;
  final String addressDetail;
  final String fullAddress;
  final bool defaultAddress;
}
