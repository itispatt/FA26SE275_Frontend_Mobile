import 'package:flutter/material.dart';

/// The one search box: hint, a clear (×) button while there is text, and the search icon, all on the
/// right. With [onSearch] the icon is a button and the keyboard's action key searches; without it the
/// list filters as the user types ([onChanged]).
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    required this.hintText,
    this.controller,
    this.onSearch,
    this.onChanged,
    this.onClear,
  });

  final String hintText;

  /// Null: the field keeps its own.
  final TextEditingController? controller;

  /// The search button or the keyboard's search key.
  final VoidCallback? onSearch;

  /// Every keystroke (also `''` after ×), e.g. to filter or to search after a pause.
  final ValueChanged<String>? onChanged;

  /// After the × button emptied the field.
  final VoidCallback? onClear;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  TextEditingController? _own;

  TextEditingController get _controller => widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  Widget build(BuildContext context) {
    final onSearch = widget.onSearch;
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        hintText: widget.hintText,
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (value.text.isNotEmpty) IconButton(icon: const Icon(Icons.close), tooltip: 'Xóa', onPressed: _clear),
              if (onSearch != null)
                IconButton(icon: const Icon(Icons.search), tooltip: 'Tìm kiếm', onPressed: onSearch)
              else if (value.text.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.search)),
            ],
          ),
        ),
      ),
      textInputAction: onSearch != null ? TextInputAction.search : TextInputAction.done,
      onChanged: widget.onChanged,
      onSubmitted: onSearch == null ? null : (_) => onSearch(),
    );
  }
}
