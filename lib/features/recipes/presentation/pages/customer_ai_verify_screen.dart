import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';

/// Bonus AI feature: upload a photo of the finished dish, pick the recipe it
/// was meant to be, and show a (mock) verification result.
class CustomerAiVerifyScreen extends StatefulWidget {
  const CustomerAiVerifyScreen({super.key});

  @override
  State<CustomerAiVerifyScreen> createState() => _CustomerAiVerifyScreenState();
}

class _CustomerAiVerifyScreenState extends State<CustomerAiVerifyScreen> {
  final _recipeService = RecipeService();
  List<Recipe> _recipes = [];
  Recipe? _expectedRecipe;
  bool _hasPhoto = false;
  bool _isVerifying = false;
  bool? _matched;

  @override
  void initState() {
    super.initState();
    _recipeService.search().then((response) {
      if (!mounted) return;
      setState(() => _recipes = response.data);
    });
  }

  Future<void> _verify() async {
    setState(() {
      _isVerifying = true;
      _matched = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _isVerifying = false;
      _matched = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Xác nhận thành quả')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          GestureDetector(
            onTap: () => setState(() => _hasPhoto = true),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(AppRadius.lg)),
                child: Center(
                  child: Icon(
                    _hasPhoto ? Icons.check_circle_outline : Icons.add_a_photo_outlined,
                    size: 40,
                    color: _hasPhoto ? AppColors.accent : AppColors.mutedForeground,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Bạn đã làm theo công thức nào?', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final recipe in _recipes)
            RadioListTile<Recipe>(
              value: recipe,
              groupValue: _expectedRecipe,
              title: Text(recipe.title),
              onChanged: (value) => setState(() => _expectedRecipe = value),
              contentPadding: EdgeInsets.zero,
            ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: _isVerifying ? 'Đang xác nhận…' : 'Xác nhận',
            isLoading: _isVerifying,
            onPressed: (_hasPhoto && _expectedRecipe != null && !_isVerifying) ? _verify : null,
          ),
          if (_matched != null) ...[
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusToneBadge(
                label: _matched! ? 'Có vẻ khớp!' : 'Chưa khớp lắm',
                tone: _matched! ? StatusTone.success : StatusTone.danger,
                icon: _matched! ? Icons.check_circle_outline : Icons.error_outline,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
