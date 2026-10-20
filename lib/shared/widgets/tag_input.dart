import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

/// Chip-style multi-value text input (used for the AI ingredient picker).
class TagInput extends StatefulWidget {
  const TagInput({super.key, required this.tags, required this.onChanged, this.hintText});

  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final String? hintText;

  @override
  State<TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<TagInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final value = raw.trim();
    if (value.isEmpty || widget.tags.contains(value)) {
      _controller.clear();
      return;
    }
    widget.onChanged([...widget.tags, value]);
    _controller.clear();
  }

  void _removeTag(String value) {
    widget.onChanged(widget.tags.where((t) => t != value).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final tag in widget.tags)
            Chip(
              label: Text(tag),
              onDeleted: () => _removeTag(tag),
              backgroundColor: AppColors.muted,
              deleteIconColor: AppColors.mutedForeground,
            ),
          SizedBox(
            width: 140,
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: widget.hintText ?? 'Thêm nguyên liệu',
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: _addTag,
            ),
          ),
        ],
      ),
    );
  }
}
