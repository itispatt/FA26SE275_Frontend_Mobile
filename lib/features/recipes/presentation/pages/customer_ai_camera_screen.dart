import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/api/loyalty_service.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../features/loyalty/domain/entities/loyalty.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../../../../shared/widgets/ingredient_picker.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../../../core/utils/quantity_utils.dart';
import '../../data/models/recipe_suggestion_models.dart';
import '../widgets/scanning_view.dart';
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

  /// Shown as the points line up top; `null` while it's still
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

  /// True while a scan tap re-checks a balance that looked too low.
  bool _isCheckingBalance = false;

  /// Bumped by every balance write, so a slow `_loadBalance` can't overwrite
  /// the newer balance a scan result just set.
  int _balanceSeq = 0;

  /// Whether this tab was visible at the last [didChangeDependencies].
  bool _wasActive = false;

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Points can change while the app is in the background (an order
    // completing, a refund), so re-read them on return when this tab is up.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted && TickerMode.valuesOf(context).enabled) _loadBalance();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps this screen alive across tab switches and mutes
    // inactive tabs with TickerMode, so its flip to enabled means "tab
    // opened": points may have been spent or earned elsewhere meanwhile
    // (video extraction in Công thức, orders). Also covers the first build.
    final isActive = TickerMode.valuesOf(context).enabled;
    if (isActive && !_wasActive) _loadBalance();
    _wasActive = isActive;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// `GET /api/v1/customers/me/loyalty`, so the customer can see their
  /// balance and the per-scan price before spending it — surfaced as the
  /// persistent points card at the top of this screen.
  Future<void> _loadBalance() async {
    if (_isProcessing) return; // The scan result carries the new balance.
    final seq = ++_balanceSeq;
    try {
      final balance = await _loyaltyService.getBalance();
      if (!mounted || seq != _balanceSeq) return;
      setState(() => _balance = balance);
    } catch (_) {
      // Non-critical — the points card just won't render.
    }
  }

  /// The shown balance is only a hint and can be stale, so a scan that looks
  /// unaffordable re-reads it before blocking; the 402 sheet only appears if
  /// the fresh balance still falls short. BE still has the final say (402).
  Future<void> _scan(ImageSource source) async {
    if (!_canAfford) {
      setState(() => _isCheckingBalance = true);
      await _loadBalance();
      if (!mounted) return;
      setState(() => _isCheckingBalance = false);
      if (!_canAfford) {
        final balance = _balance!;
        _showRecognitionErrorSheet(
          RecipeSuggestionApiException(
            402,
            'Bạn cần ${balance.ingredientImagePrice} điểm cho mỗi lần quét, hiện có ${balance.balance} điểm.',
            code: 'INSUFFICIENT_POINTS',
          ),
        );
        return;
      }
    }
    await _pickImage(source);
  }

  /// Only a UX hint (balance can be stale) — BE still decides and answers 402.
  bool get _canAfford {
    final balance = _balance;
    return balance == null || balance.balance >= balance.ingredientImagePrice;
  }

  Future<void> _pickFromCamera() => _scan(ImageSource.camera);

  Future<void> _pickFromGallery() => _scan(ImageSource.gallery);

  Future<void> _pickImage(ImageSource source) async {
    try {
      // The backend takes ≤ 5 MB and ≤ 16M px, and shrinks the long side to
      // 1536 px anyway, so a bigger photo only costs upload time.
      final picked = await _picker.pickImage(source: source, imageQuality: 85, maxWidth: 2048, maxHeight: 2048);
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
          ..addAll(
            result.ingredients.map(
              (item) => item.matched && item.ingredientId != null
                  ? item.toSelected(item.ingredientId!, item.ingredientName ?? item.vietnameseName)
                  : null,
            ),
          );
        final balance = _balance;
        if (balance != null) {
          _balanceSeq++;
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
  /// daily quota used up, not enough points, the feature switched off and a
  /// client-side timeout all route to manual entry, since retrying can't help
  /// (or may charge twice); not enough points and the timeout also offer the
  /// points history; any other failure (bad image, AI busy) offers a retry.
  Future<void> _showRecognitionErrorSheet(RecipeSuggestionApiException e) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Root navigator: on the tab's navigator, Android back exits the app.
      useRootNavigator: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext).textTheme;
        final code = e.code;
        final (title, icon) = switch (code) {
          'IMAGE_RATE_LIMIT_EXCEEDED' => ('Hết lượt quét hôm nay', Icons.hourglass_bottom),
          'INSUFFICIENT_POINTS' => ('Không đủ điểm thưởng', Icons.toll_outlined),
          'VISION_NOT_CONFIGURED' => ('Tính năng đang tạm tắt', Icons.block),
          RecipeSuggestionApiException.clientTimeout => ('Chưa nhận được kết quả', Icons.schedule),
          _ => ('Không thể nhận diện ảnh', Icons.error_outline),
        };
        final showHistory = code == 'INSUFFICIENT_POINTS' || code == RecipeSuggestionApiException.clientTimeout;
        final manualOnly = showHistory || code == 'IMAGE_RATE_LIMIT_EXCEEDED' || code == 'VISION_NOT_CONFIGURED';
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
                if (showHistory)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppButton(
                      label: 'Xem lịch sử điểm',
                      variant: AppButtonVariant.outline,
                      onPressed: () async {
                        Navigator.of(sheetContext).pop();
                        await context.push(RoutePaths.customerLoyaltyHistory);
                        if (mounted) _loadBalance();
                      },
                    ),
                  ),
                if (manualOnly)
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
  /// Photo picks first, so an ingredient also added by hand keeps the amount
  /// read from the photo.
  List<SelectedIngredient> get _allSelected =>
      SelectedIngredient.merge(_chosen.whereType<SelectedIngredient>().toList(), _manual);

  void _confirm() {
    final selected = _allSelected;
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(selected);
    } else {
      context.push(RoutePaths.customerAiIngredients, extra: selected);
    }
  }

  /// Three states: nothing scanned yet (or the scan failed), scanning, and
  /// the result to review.
  @override
  Widget build(BuildContext context) {
    final result = _result;
    return PopScope(
      canPop: result == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(result == null ? 'Quét nguyên liệu' : 'Kết quả quét'),
          // The AI-Scan tab has no automatic back button; a result needs one.
          leading: result == null ? null : BackButton(onPressed: _handleBack),
        ),
        body: _isProcessing && _image != null
            ? ScanningView(image: _image!)
            : result == null
            ? _buildCapture(context)
            : _buildResult(context, result),
      ),
    );
  }

  Widget _buildCapture(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    // Not gated on [_canAfford]: a stale low balance must not block a scan
    // the customer can actually pay for — see [_scan].
    final canScan = !_isProcessing && !_isCheckingBalance;
    return RefreshIndicator(
      onRefresh: _loadBalance,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_balance != null) ...[
              _PointsLine(
                balance: _balance!,
                onViewHistory: () async {
                  await context.push(RoutePaths.customerLoyaltyHistory);
                  if (mounted) _loadBalance();
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: _Viewfinder(image: _image),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (_error != null) ...[
              Text(
                _error!,
                style: theme.bodyMedium?.copyWith(color: AppColors.destructive),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            AppButton(
              label: 'Chụp ảnh',
              size: AppButtonSize.lg,
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              onPressed: canScan ? _pickFromCamera : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Chọn từ thư viện',
              variant: AppButtonVariant.outline,
              size: AppButtonSize.lg,
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              onPressed: canScan ? _pickFromGallery : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(onPressed: _goManualEntry, child: const Text('Nhập tay nguyên liệu')),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context, IngredientImageRecognitionResult result) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final selectedCount = _allSelected.length;
    final tooMany = selectedCount > maxSuggestionIngredients;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (_image != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Image.file(
                          _image!,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.square(dimension: 72),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        'Còn ${result.remainingDailyQuota} lượt chụp hôm nay · ${result.pointsBalance} điểm',
                        style: muted,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _retake,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Chụp lại'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                // An empty result is still charged.
                if (result.ingredients.isEmpty)
                  Text(
                    'AI không nhận ra nguyên liệu nào trong ảnh. Lượt quét và ${result.pointsCharged} điểm '
                    'của lần này đã bị tính. Hãy chụp rõ hơn hoặc nhập tay.',
                    style: theme.bodyMedium,
                  )
                else ...[
                  Text('Đã nhận diện (${result.ingredients.length})', style: theme.titleMedium),
                  Text('Chỉnh sửa nếu cần. Số lượng có thể nhập hoặc sửa ở bước sau.', style: muted),
                  const SizedBox(height: AppSpacing.sm),
                  for (var i = 0; i < result.ingredients.length; i++) _recognizedRow(context, i, result.ingredients[i]),
                ],
                const SizedBox(height: AppSpacing.md),
                Text('Thêm nguyên liệu', style: theme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                IngredientPicker(
                  selected: _manual,
                  onChanged: (value) => setState(() => _manual = value),
                  // The cap is on photo + manual picks together.
                  maxCount: _manual.length + (maxSuggestionIngredients - selectedCount).clamp(0, maxSuggestionIngredients),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tooMany) ...[
                Text(
                  'Tối đa $maxSuggestionIngredients nguyên liệu, hãy bỏ bớt ${selectedCount - maxSuggestionIngredients}.',
                  style: theme.bodySmall?.copyWith(color: AppColors.destructive),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                label: 'Xác nhận ($selectedCount)',
                size: AppButtonSize.lg,
                onPressed: selectedCount > 0 && !tooMany ? _confirm : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The amount read from the photo, if any. A number whose unit didn't
  /// match the catalog shows the raw words; the unit is picked on the next screen.
  String? _amountLabel(RecognizedIngredient item) {
    final quantity = item.quantity;
    if (quantity == null) return null;
    if (item.unitId != null) return 'Lượng: ${formatAmount(quantity, item.unitName)}';
    return 'Lượng: ${item.quantityText ?? formatQuantity(quantity)} (chọn đơn vị ở bước sau)';
  }

  Widget _recognizedRow(BuildContext context, int index, RecognizedIngredient item) {
    final theme = Theme.of(context).textTheme;
    final chosen = _chosen[index];
    final amount = _amountLabel(item);
    final allergyNames = item.myAllergenWarnings.map((a) => a.name).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.vietnameseName.isNotEmpty ? item.vietnameseName : item.observedName, style: theme.bodyMedium),
          if (item.uncertain || allergyNames.isNotEmpty || item.notVegetarianWarning) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (item.uncertain)
                  const StatusToneBadge(label: 'Cần kiểm tra', icon: Icons.help_outline, tone: StatusTone.warning),
                if (allergyNames.isNotEmpty)
                  StatusToneBadge(
                    label: 'Bạn dị ứng: $allergyNames',
                    icon: Icons.warning_amber_rounded,
                    tone: StatusTone.danger,
                  ),
                // Not red: that stays reserved for allergies.
                if (item.notVegetarianWarning)
                  const StatusToneBadge(
                    label: 'Nguyên liệu không chay',
                    icon: Icons.info_outline,
                    tone: StatusTone.warning,
                  ),
              ],
            ),
          ],
          if (amount != null)
            Text(amount, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          const SizedBox(height: AppSpacing.xs),
          if (item.matched && item.ingredientId != null)
            AppChip.choice(
              label: item.ingredientName ?? item.vietnameseName,
              selected: chosen?.id == item.ingredientId,
              onSelected: (_) => _toggleChoice(
                index,
                item.toSelected(item.ingredientId!, item.ingredientName ?? item.vietnameseName),
              ),
            )
          else if (item.candidates.isEmpty)
            Text(
              'Không chắc chắn, hãy tìm và thêm ở mục "Thêm nguyên liệu" bên dưới.',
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
                      item.toSelected(candidate.ingredientId, candidate.ingredientName),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// One-line points summary: balance and the price of a scan, so the customer
/// can decide *before* tapping the camera. Opens the points history.
class _PointsLine extends StatelessWidget {
  const _PointsLine({required this.balance, required this.onViewHistory});

  final LoyaltyBalance balance;
  final VoidCallback onViewHistory;

  @override
  Widget build(BuildContext context) {
    final affordable = balance.balance >= balance.ingredientImagePrice;
    return Material(
      color: AppColors.input,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onViewHistory,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              const Icon(Icons.toll_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  affordable
                      ? '${balance.balance} điểm · ${balance.ingredientImagePrice} điểm mỗi lần quét'
                      : 'Bạn cần ${balance.ingredientImagePrice} điểm, hiện có ${balance.balance}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: affordable ? null : AppColors.destructive),
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}

/// Square capture area with four corner marks; shows the picked photo when its
/// scan failed.
class _Viewfinder extends StatelessWidget {
  const _Viewfinder({required this.image});

  final File? image;

  @override
  Widget build(BuildContext context) {
    const corner = BorderSide(color: AppColors.primary, width: 3);
    const radius = Radius.circular(AppRadius.xl);
    Widget mark(Alignment alignment) {
      final top = alignment.y < 0;
      final left = alignment.x < 0;
      return Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: SizedBox.square(
            dimension: 32,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: top ? corner : BorderSide.none,
                  bottom: top ? BorderSide.none : corner,
                  left: left ? corner : BorderSide.none,
                  right: left ? BorderSide.none : corner,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: const BorderRadius.all(radius),
        child: ColoredBox(
          color: AppColors.muted,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image != null)
                Image.file(image!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())
              else
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.center_focus_weak, size: 48, color: AppColors.mutedForeground),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Đặt nguyên liệu vào khung hình', style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              mark(Alignment.topLeft),
              mark(Alignment.topRight),
              mark(Alignment.bottomLeft),
              mark(Alignment.bottomRight),
            ],
          ),
        ),
      ),
    );
  }
}
