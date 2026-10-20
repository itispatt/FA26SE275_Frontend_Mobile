/// Request body for creating/updating a saved address — mirrors the
/// backend's `CustomerAddressRequest` record.
class CustomerAddressDTO {
  const CustomerAddressDTO({
    required this.receiverName,
    required this.receiverPhone,
    required this.provinceCode,
    required this.districtCode,
    required this.wardCode,
    required this.addressDetail,
    required this.fullAddress,
    this.defaultAddress,
  });

  final String receiverName;
  final String receiverPhone;
  final String provinceCode;
  final String districtCode;
  final String wardCode;
  final String addressDetail;
  final String fullAddress;
  final bool? defaultAddress;

  Map<String, dynamic> toJson() => {
    'receiverName': receiverName,
    'receiverPhone': receiverPhone,
    'provinceCode': provinceCode,
    'districtCode': districtCode,
    'wardCode': wardCode,
    'addressDetail': addressDetail,
    'fullAddress': fullAddress,
    if (defaultAddress != null) 'defaultAddress': defaultAddress,
  };
}
