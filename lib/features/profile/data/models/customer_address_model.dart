import '../../domain/entities/customer_address.dart';

class CustomerAddressModel {
  const CustomerAddressModel({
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

  factory CustomerAddressModel.fromJson(Map<String, dynamic> json) {
    return CustomerAddressModel(
      id: json['id'] as String,
      receiverName: json['receiverName'] as String? ?? '',
      receiverPhone: json['receiverPhone'] as String? ?? '',
      provinceCode: json['provinceCode'] as String? ?? '',
      districtCode: json['districtCode'] as String? ?? '',
      wardCode: json['wardCode'] as String? ?? '',
      addressDetail: json['addressDetail'] as String? ?? '',
      fullAddress: json['fullAddress'] as String? ?? '',
      defaultAddress: json['defaultAddress'] as bool? ?? false,
    );
  }

  CustomerAddress toEntity() => CustomerAddress(
    id: id,
    receiverName: receiverName,
    receiverPhone: receiverPhone,
    provinceCode: provinceCode,
    districtCode: districtCode,
    wardCode: wardCode,
    addressDetail: addressDetail,
    fullAddress: fullAddress,
    defaultAddress: defaultAddress,
  );
}
