import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Mirrors `src/components/ui/input.tsx`. Relies on the global
/// `InputDecorationTheme` set in [AppTheme.light] for colors/radius, so this
/// stub mainly standardizes the label/error/prefix API shape used across
/// role features.
class AppInput extends StatelessWidget {
  const AppInput({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.errorText,
    this.obscureText = false,
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.onChanged,
    this.maxLines = 1,
    this.maxLength,
    this.showCounter = true,
    this.isOptional = false,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? errorText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final int? maxLines;

  /// Hard character limit, e.g. a backend `@Size(max)`.
  final int? maxLength;

  /// Whether [maxLength] shows its counter. Off for short fields such as a
  /// phone number, where it says nothing useful.
  final bool showCounter;

  /// Adds a muted "(không bắt buộc)" after [label].
  final bool isOptional;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          AppFieldLabel(label!, hasError: errorText != null, isOptional: isOptional),
        ],
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          enabled: enabled,
          onChanged: onChanged,
          maxLines: maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hintText,
            errorText: errorText,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            counterText: showCounter ? null : '',
          ),
        ),
      ],
    );
  }
}

/// Muted "(không bắt buộc)" that follows the label of an optional field. Use
/// it directly in a heading that isn't an [AppFieldLabel].
const optionalLabelSuffix = TextSpan(
  text: ' (không bắt buộc)',
  style: TextStyle(color: AppColors.mutedForeground, fontWeight: FontWeight.w400),
);

/// Label sitting above a form field (also used by dropdowns), turning red
/// together with the field when it has an error.
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(this.text, {super.key, this.hasError = false, this.isOptional = false});

  final String text;
  final bool hasError;
  final bool isOptional;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (isOptional) optionalLabelSuffix,
          ],
        ),
        style: hasError ? style?.copyWith(color: theme.colorScheme.error) : style,
      ),
    );
  }
}
