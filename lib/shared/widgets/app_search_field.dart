import 'package:flutter/material.dart';

/// The one search box: hint, a clear (×) button while there is text, and a search button, both on
/// the right. The keyboard's action key searches too.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onSearch,
    this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final String hintText;

  /// The search button or the keyboard's search key.
  final VoidCallback onSearch;

  /// Every keystroke, e.g. to search after a pause.
  final ValueChanged<String>? onChanged;

  /// After the × button emptied the field. Null: the field is just emptied.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hintText,
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Xóa',
                  onPressed: () {
                    controller.clear();
                    onClear?.call();
                  },
                ),
              IconButton(icon: const Icon(Icons.search), tooltip: 'Tìm kiếm', onPressed: onSearch),
            ],
          ),
        ),
      ),
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: (_) => onSearch(),
    );
  }
}
