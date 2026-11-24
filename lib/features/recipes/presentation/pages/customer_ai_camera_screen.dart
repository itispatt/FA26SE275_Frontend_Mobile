import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/api/recipe_service.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/models/recipe_suggestion_models.dart';

/// Real camera/gallery capture via `image_picker`, sent to
/// `POST /api/v1/recipe-suggestions/images/recognize`. Each recognized item
/// is either a confident [RecognizedIngredient.matched] pick (used as-is) or
/// offered as a list of [RecognizedIngredient.candidates] for the user to
/// choose from — items left unresolved are simply not returned on confirm.
class CustomerAiCameraScreen extends StatefulWidget {
  const CustomerAiCameraScreen({super.key});

  @override
  State<CustomerAiCameraScreen> createState() => _CustomerAiCameraScreenState();
}

class _CustomerAiCameraScreenState extends State<CustomerAiCameraScreen> {
  final ImagePicker _picker = ImagePicker();
  final _recipeService = RecipeService();

  File? _image;
  IngredientImageRecognitionResult? _result;

  /// One entry per [IngredientImageRecognitionResult.ingredients] row, the
  /// ingredient currently chosen for it (pre-filled for a confident match,
  /// null until the user picks one for an unmatched row).
  final List<SelectedIngredient?> _chosen = [];

  bool _isProcessing = false;
  String? _error;

  Future<void> _pickFromCamera() => _pickImage(ImageSource.camera);

  Future<void> _pickFromGallery() => _pickImage(ImageSource.gallery);

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null || !mounted) return;
      setState(() {
        _image = File(picked.path);
        _result = null;
        _chosen.clear();
        _error = null;
      });
      await _recognizeIngredients(_image!);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở ${source == ImageSource.camera ? "máy ảnh" : "thư viện ảnh"}: $e');
    }
  }

  Future<void> _recognizeIngredients(File image) async {
    setState(() {
      _isProcessing = true;
      _error = null;
    });
    try {
      final result = await _recipeService.recognizeIngredientImage(image);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _result = result;
        _chosen
          ..clear()
          ..addAll(result.ingredients.map(
            (item) => item.matched && item.ingredientId != null
                ? SelectedIngredient(id: item.ingredientId!, name: item.ingredientName ?? item.vietnameseName)
                : null,
          ));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _error = e is Exception ? e.toString().replaceFirst('Exception: ', '') : 'Không thể nhận diện nguyên liệu: $e';
      });
    }
  }

  void _chooseCandidate(int index, IngredientCandidate candidate) {
    setState(() => _chosen[index] = SelectedIngredient(id: candidate.ingredientId, name: candidate.ingredientName));
  }

  void _retake() {
    setState(() {
      _image = null;
      _result = null;
      _chosen.clear();
      _error = null;
    });
  }

  /// Reached either via `context.push` (from [CustomerAiIngredientScreen],
  /// which awaits the pop result) or via `context.go` to the AI-Scan shell
  /// tab (e.g. from the bottom nav on another screen), where this is the
  /// branch's only page and there is nothing to pop to.
  void _confirm() {
    final selected = _chosen.whereType<SelectedIngredient>().toList();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(selected);
    } else {
      context.push(RoutePaths.customerAiIngredients, extra: selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final result = _result;
    final hasConfirmable = _chosen.whereType<SelectedIngredient>().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Quét nguyên liệu')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Container(
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(12)),
                clipBehavior: Clip.antiAlias,
                child: Center(
                  child: _isProcessing
                      ? const CircularProgressIndicator()
                      : _image != null
                          ? Image.file(_image!, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
                          : const Icon(Icons.camera_alt_outlined, size: 48, color: AppColors.mutedForeground),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_error != null) ...[
              Text(_error!, style: theme.bodyMedium?.copyWith(color: AppColors.destructive)),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (result != null) ...[
              Text(
                'Còn ${result.remainingDailyQuota} lượt chụp hôm nay · ${result.pointsBalance} điểm',
                style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (_image == null)
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Máy ảnh',
                      variant: AppButtonVariant.outline,
                      icon: const Icon(Icons.camera_outlined, size: 18),
                      onPressed: _isProcessing ? null : _pickFromCamera,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Thư viện ảnh',
                      variant: AppButtonVariant.outline,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      onPressed: _isProcessing ? null : _pickFromGallery,
                    ),
                  ),
                ],
              )
            else
              AppButton(
                label: 'Chụp lại',
                variant: AppButtonVariant.outline,
                icon: const Icon(Icons.refresh, size: 18),
                onPressed: _isProcessing ? null : _retake,
              ),
            if (result != null) ...[
              const SizedBox(height: AppSpacing.lg),
              if (result.ingredients.isEmpty)
                Text('Không nhận diện được nguyên liệu nào, hãy nhập tay nhé.', style: theme.bodyMedium)
              else ...[
                Text('Nguyên liệu đã nhận diện — chỉnh sửa nếu cần', style: theme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < result.ingredients.length; i++) _recognizedRow(context, i, result.ingredients[i]),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(label: 'Xác nhận', onPressed: hasConfirmable ? _confirm : null),
            ],
          ],
        ),
      ),
    );
  }

  Widget _recognizedRow(BuildContext context, int index, RecognizedIngredient item) {
    final theme = Theme.of(context).textTheme;
    final chosen = _chosen[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.vietnameseName.isNotEmpty ? item.vietnameseName : item.observedName, style: theme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          if (item.matched)
            Chip(
              label: Text(chosen?.name ?? item.ingredientName ?? ''),
              avatar: const Icon(Icons.check_circle, size: 16, color: AppColors.accent),
              backgroundColor: AppColors.muted,
            )
          else if (item.candidates.isEmpty)
            Text(
              'Không chắc chắn, hãy thêm nguyên liệu này bằng tay ở màn trước.',
              style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
            )
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final candidate in item.candidates)
                  ChoiceChip(
                    label: Text(candidate.ingredientName),
                    selected: chosen?.id == candidate.ingredientId,
                    onSelected: (_) => _chooseCandidate(index, candidate),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
