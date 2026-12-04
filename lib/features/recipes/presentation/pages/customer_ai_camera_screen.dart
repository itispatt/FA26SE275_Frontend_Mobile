import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/api/loyalty_service.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../features/loyalty/domain/entities/loyalty.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/ingredient_picker.dart';
import '../../data/models/recipe_suggestion_models.dart';
import '../../../../core/network/api_error_messages.dart';

/// Real camera/gallery capture via `image_picker`, sent to
/// `POST /api/v1/recipe-suggestions/images/recognize`. Each recognized item
/// is either a confident [RecognizedIngredient.matched] pick (pre-selected) or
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
  final _loyaltyService = LoyaltyService();

  File? _image;
  ImageSource? _lastSource;
  IngredientImageRecognitionResult? _result;

  /// Shown as the persistent points card up top; `null` while it's still
  /// loading or if [LoyaltyService.getBalance] failed (non-critical — the
  /// card just doesn't render rather than blocking the scan flow).
  LoyaltyBalance? _balance;

  /// One entry per [IngredientImageRecognitionResult.ingredients] row, the
  /// ingredient currently chosen for it (pre-filled for a confident match,
  /// null until the user picks one for an unmatched row).
  final List<SelectedIngredient?> _chosen = [];

  /// Ingredients added by hand through [IngredientPicker] — independent of
  /// any scan, so the customer can skip the camera entirely.
  List<SelectedIngredient> _manual = [];

  bool _isProcessing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  /// `GET /api/v1/customers/me/loyalty`, so the customer can see their
  /// balance and the per-scan price before spending it — surfaced as the
  /// persistent points card at the top of this screen.
  Future<void> _loadBalance() async {
    try {
      final balance = await _loyaltyService.getBalance();
      if (!mounted) return;
      setState(() => _balance = balance);
    } catch (_) {
      // Non-critical — the points card just won't render.
    }
  }

  /// Only a UX hint (balance can be stale) — BE still decides and answers 402.
  bool get _canAfford {
    final balance = _balance;
    return balance == null || balance.balance >= balance.ingredientImagePrice;
  }

  Future<void> _pickFromCamera() => _pickImage(ImageSource.camera);

  Future<void> _pickFromGallery() => _pickImage(ImageSource.gallery);

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null || !mounted) return;
      _lastSource = source;
      setState(() {
        _image = File(picked.path);
        _result = null;
        _chosen.clear();
        _error = null;
      });
      await _recognizeIngredients(_image!);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở ${source == ImageSource.camera ? "máy ảnh" : "thư viện ảnh"}.');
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
        final balance = _balance;
        if (balance != null) {
          _balance = LoyaltyBalance(
            balance: result.pointsBalance,
            ingredientImagePrice: balance.ingredientImagePrice,
            recipeVideoPrice: balance.recipeVideoPrice,
          );
        }
      });
    } on RecipeSuggestionApiException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      // A failed scan may have been refunded, so the shown balance can be stale.
      _loadBalance();
      _showRecognitionErrorSheet(e);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _error = displayErrorMessage(e, fallback: 'Không thể nhận diện nguyên liệu.');
      });
      _loadBalance();
    }
  }

  /// Dedicated bottom sheet per failure branch of
  /// `POST /recipe-suggestions/images/recognize`, each with the action that
  /// actually gets the customer unblocked instead of a bare error message:
  /// 429 (daily quota used up) and 402 (not enough points) both route to
  /// manual entry; 402 additionally offers the points history screen; any
  /// other failure (bad image, AI timeout/overload) offers a retry.
  Future<void> _showRecognitionErrorSheet(RecipeSuggestionApiException e) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Root navigator: on the tab's navigator, Android back exits the app.
      useRootNavigator: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext).textTheme;
        final statusCode = e.statusCode;
        final (title, icon) = switch (statusCode) {
          429 => ('Hết lượt quét hôm nay', Icons.hourglass_bottom),
          402 => ('Không đủ điểm thưởng', Icons.toll_outlined),
          _ => ('Không thể nhận diện ảnh', Icons.error_outline),
        };
        return SafeArea(
          top: false,
          minimum: EdgeInsets.zero,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.base,
              AppSpacing.base,
              AppSpacing.base,
              AppSpacing.base + MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, color: AppColors.destructive),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(title, style: theme.titleMedium)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(e.message, style: theme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                if (statusCode == 402)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppButton(
                      label: 'Xem lịch sử điểm',
                      variant: AppButtonVariant.outline,
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push(RoutePaths.customerLoyaltyHistory);
                      },
                    ),
                  ),
                if (statusCode == 429 || statusCode == 402)
                  AppButton(
                    label: 'Nhập tay nguyên liệu',
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _goManualEntry();
                    },
                  )
                else
                  AppButton(
                    label: 'Thử lại',
                    onPressed: _lastSource == null
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            _pickImage(_lastSource!);
                          },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Bails out of image recognition into [RoutePaths.customerAiIngredients]
  /// for manual entry — same destination [_confirm] uses, just with nothing
  /// pre-selected.
  void _goManualEntry() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(<SelectedIngredient>[]);
    } else {
      context.push(RoutePaths.customerAiIngredients);
    }
  }

  /// A scan result was paid for with points, so don't drop it on one Back.
  Future<void> _handleBack() async {
    final discard = await confirmDiscard(
      context,
      title: 'Bỏ kết quả quét?',
      message: 'Lượt quét này đã được tính. Bỏ đi thì bạn phải quét lại.',
    );
    if (!discard || !mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      _retake(); // The AI-Scan tab has nothing to pop to.
    }
  }

  /// Tapping the chosen chip again clears the row, so it isn't sent on confirm.
  void _toggleChoice(int index, SelectedIngredient ingredient) {
    setState(() => _chosen[index] = _chosen[index]?.id == ingredient.id ? null : ingredient);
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
    final selected = {..._chosen.whereType<SelectedIngredient>(), ..._manual}.toList();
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
    final hasConfirmable = _chosen.whereType<SelectedIngredient>().isNotEmpty || _manual.isNotEmpty;
    return PopScope(
      canPop: _result == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Quét nguyên liệu')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_balance != null) ...[
                _PointsCard(
                  balance: _balance!,
                  onViewHistory: () async {
                    await context.push(RoutePaths.customerLoyaltyHistory);
                    if (mounted) _loadBalance();
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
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
                        onPressed: _isProcessing || !_canAfford ? null : _pickFromCamera,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Thư viện ảnh',
                        variant: AppButtonVariant.outline,
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        onPressed: _isProcessing || !_canAfford ? null : _pickFromGallery,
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
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('Hoặc nhập tay nguyên liệu', style: theme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Không cần chụp ảnh — bạn có thể tự thêm nguyên liệu nếu quét không nhận diện được.',
                style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
              ),
              const SizedBox(height: AppSpacing.sm),
              IngredientPicker(selected: _manual, onChanged: (value) => setState(() => _manual = value)),
              const SizedBox(height: AppSpacing.lg),
              AppButton(label: 'Xác nhận', onPressed: hasConfirmable ? _confirm : null),
            ],
          ),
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
          if (item.matched && item.ingredientId != null)
            AppChip.choice(
              label: item.ingredientName ?? item.vietnameseName,
              selected: chosen?.id == item.ingredientId,
              onSelected: (_) => _toggleChoice(
                index,
                SelectedIngredient(id: item.ingredientId!, name: item.ingredientName ?? item.vietnameseName),
              ),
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
                  AppChip.choice(
                    label: candidate.ingredientName,
                    selected: chosen?.id == candidate.ingredientId,
                    onSelected: (_) => _toggleChoice(
                      index,
                      SelectedIngredient(id: candidate.ingredientId, name: candidate.ingredientName),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Persistent points summary at the top of the screen — balance plus the
/// price of the scan it's about to be spent on (`ingredientImagePrice`), so
/// the customer can decide *before* tapping camera/gallery. Tapping it opens
/// [RoutePaths.customerLoyaltyHistory] for the full transaction history.
class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.balance, required this.onViewHistory});

  final LoyaltyBalance balance;
  final VoidCallback onViewHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onViewHistory,
      child: Row(
        children: [
          const Icon(Icons.toll_outlined, color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${balance.balance} điểm', style: theme.titleMedium),
                Text(
                  balance.balance >= balance.ingredientImagePrice
                      ? 'Mỗi lần quét: ${balance.ingredientImagePrice} điểm'
                      : 'Bạn cần ${balance.ingredientImagePrice} điểm, hiện có ${balance.balance}',
                  style: theme.bodySmall?.copyWith(
                    color: balance.balance >= balance.ingredientImagePrice ? AppColors.mutedForeground : AppColors.destructive,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.mutedForeground),
        ],
      ),
    );
  }
}
