import 'package:flutter/material.dart';

import '../../core/theme/app_spacing.dart';
import '../../features/orders/domain/entities/shipping_option.dart';
import 'app_input.dart';

/// Tỉnh/Thành phố → Quận/Huyện → Phường/Xã, each with its label. A level is disabled until the one above
/// it is picked. Loading the next level's options stays with the screen: it only passes them in.
class AddressCascadeFields extends StatelessWidget {
  const AddressCascadeFields({
    super.key,
    required this.city,
    required this.district,
    required this.ward,
    required this.cities,
    required this.districts,
    required this.wards,
    required this.onCityChanged,
    required this.onDistrictChanged,
    required this.onWardChanged,
  });

  final AddressOption? city;
  final AddressOption? district;
  final AddressOption? ward;
  final List<AddressOption> cities;
  final List<AddressOption> districts;
  final List<AddressOption> wards;
  final ValueChanged<AddressOption?> onCityChanged;
  final ValueChanged<AddressOption?> onDistrictChanged;
  final ValueChanged<AddressOption?> onWardChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _level(label: 'Tỉnh/Thành phố', hint: 'Chọn tỉnh/thành phố', value: city, options: cities, onChanged: onCityChanged),
        const SizedBox(height: AppSpacing.sm),
        _level(
          label: 'Quận/Huyện',
          hint: 'Chọn quận/huyện',
          value: district,
          options: districts,
          onChanged: city == null ? null : onDistrictChanged,
        ),
        const SizedBox(height: AppSpacing.sm),
        _level(
          label: 'Phường/Xã',
          hint: 'Chọn phường/xã',
          value: ward,
          options: wards,
          onChanged: district == null ? null : onWardChanged,
        ),
      ],
    );
  }

  Widget _level({
    required String label,
    required String hint,
    required AddressOption? value,
    required List<AddressOption> options,
    required ValueChanged<AddressOption?>? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFieldLabel(label),
        DropdownButtonFormField<AddressOption>(
          initialValue: value,
          isExpanded: true,
          hint: Text(hint),
          items: [for (final option in options) DropdownMenuItem(value: option, child: Text(option.name))],
          onChanged: onChanged,
        ),
      ],
    );
  }
}
