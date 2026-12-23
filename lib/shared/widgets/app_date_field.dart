import 'package:flutter/material.dart';

import '../../core/theme/app_radius.dart';
import 'app_input.dart';

/// A date picked from a dialog, drawn like an [AppInput] so it reads as a form field, not a button.
/// Tapping it calls [onTap] (open the picker there); while there is a value and [onClear] is set, an ×
/// inside the field clears it.
class AppDateField extends StatelessWidget {
  const AppDateField({
    super.key,
    required this.label,
    required this.value,
    required this.hintText,
    required this.onTap,
    this.onClear,
    this.errorText,
    this.isOptional = false,
    this.icon = Icons.event_outlined,
  });

  final String label;

  /// The picked date as shown to the user, or null when none is picked.
  final String? value;
  final String hintText;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final String? errorText;
  final bool isOptional;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, hasError: errorText != null, isOptional: isOptional),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InputDecorator(
            isEmpty: value == null,
            decoration: InputDecoration(
              enabled: enabled,
              hintText: hintText,
              errorText: errorText,
              prefixIcon: Icon(icon),
              suffixIcon: value != null && onClear != null
                  ? IconButton(icon: const Icon(Icons.close), tooltip: 'Xoá ${label.toLowerCase()}', onPressed: onClear)
                  : null,
            ),
            child: Text(value ?? ''),
          ),
        ),
      ],
    );
  }
}
