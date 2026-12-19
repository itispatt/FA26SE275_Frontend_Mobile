import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/filter_sheet.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/bookmark_icon_button.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/api/loyalty_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../features/loyalty/domain/entities/loyalty.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/recipe_video_extraction_models.dart';
import 'customer_video_extraction_screen.dart';
import '../widgets/extraction_warning.dart';
import '../../../../core/network/api_error_messages.dart';

class CustomerRecipesScreen extends StatefulWidget {
  const CustomerRecipesScreen({super.key});

  @override
  State<CustomerRecipesScreen> createState() => _CustomerRecipesScreenState();
}

class _CustomerRecipesScreenState extends State<CustomerRecipesScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  // Guards against a slow response from the previous tab overwriting the list.
  int _requestSeq = 0;
  final _recipeService = RecipeService();
  final _search = TextEditingController();
  static const _searchDebounce = Duration(milliseconds: 400);
  Timer? _searchTimer;
  // Query of the last request sent, so typing that ends up unchanged
  // (extra spaces, delete-and-retype) doesn't flash the skeleton again.
  String _lastQuery = '';

  /// Filter sheet selection, shared by both tabs.
  Map<String, Object> _filters = {};
  static const _sortNewest = 'newest';
  static const _sortOldest = 'oldest';
  static const _allergyShowAll = 'showAll';
  static const _allergyHideMine = 'hideMine';
  static const _dietShowAll = 'showAll';
  static const _dietVegetarian = 'vegetarian';
  List<Recipe> _recipes = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasNext = false;
  int _page = 0;
  final _scroll = ScrollController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (!_tabs.indexIsChanging) {
          _searchTimer?.cancel();
          _load();
        }
      });
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _scroll.dispose();
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  /// [refresh] is pull-to-refresh: the current list stays on screen (no
  /// skeleton swap under the indicator) and a failure keeps it, showing a
  /// SnackBar instead of the error state.
  Future<void> _load({bool refresh = false}) async {
    final seq = ++_requestSeq;
    final query = _normalizedQuery;
    _lastQuery = query;
    setState(() {
      // Bumping the seq orphans any in-flight `_loadMore`, so its footer
      // spinner has to be cleared here either way.
      _isLoadingMore = false;
      if (!refresh) {
        _isLoading = true;
        _error = null;
        _recipes = [];
        _page = 0;
        _hasNext = false;
      }
    });
    try {
      final response = await _recipeService.search(
        query: query,
        difficulty: _filters['difficulty'] as RecipeDifficulty?,
        categoryId: _filters['category'] as String?,
        oldestFirst: _filters['sort'] == _sortOldest,
        excludeMyAllergens: _filters['allergy'] == _allergyHideMine,
        vegetarianOnly: _filters['diet'] == _dietVegetarian,
        personalOnly: _isPersonalTab,
      );
      if (!mounted || seq != _requestSeq) return;
      setState(() {
        _recipes = response.data;
        _page = 0;
        _hasNext = response.hasNextPage;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || seq != _requestSeq) return;
      if (refresh && _error == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể làm mới công thức.'))));
        return;
      }
      setState(() {
        _error = 'Không thể tải công thức. Kéo để thử lại.';
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() => _load(refresh: true);

  void _onScroll() {
    if (_scroll.position.extentAfter < 400) _loadMore();
  }

  Future<void> _loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasNext) return;
    final seq = _requestSeq;
    setState(() => _isLoadingMore = true);
    try {
      final response = await _recipeService.search(
        query: _lastQuery,
        difficulty: _filters['difficulty'] as RecipeDifficulty?,
        categoryId: _filters['category'] as String?,
        oldestFirst: _filters['sort'] == _sortOldest,
        excludeMyAllergens: _filters['allergy'] == _allergyHideMine,
        vegetarianOnly: _filters['diet'] == _dietVegetarian,
        personalOnly: _isPersonalTab,
        page: _page + 1,
      );
      if (!mounted || seq != _requestSeq) return;
      final known = {for (final r in _recipes) r.id};
      setState(() {
        _page += 1;
        _recipes = [
          ..._recipes,
          for (final r in response.data)
            if (!known.contains(r.id)) r,
        ];
        _hasNext = response.hasNextPage;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || seq != _requestSeq) return;
      // Keep what's loaded; the next scroll near the end retries.
      setState(() => _isLoadingMore = false);
    }
  }

  bool get _isPersonalTab => _tabs.index == 1;

  /// Trimmed with inner whitespace collapsed. Diacritics and case are left
  /// as typed: the BE does the Vietnamese matching, and `normalizeForSearch`
  /// (which folds y→i) would change what the user meant.
  String get _normalizedQuery => _search.text.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Search button / keyboard action: runs immediately, skipping the debounce.
  void _applySearch() {
    _searchTimer?.cancel();
    _load();
  }

  void _onSearchChanged(String _) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDebounce, () {
      if (!mounted || _normalizedQuery == _lastQuery) return;
      _load();
    });
  }

  void _clearSearch() {
    _searchTimer?.cancel();
    _search.clear();
    if (_lastQuery.isNotEmpty) _load();
  }

  /// Sheet (pick + validate + confirm price) → full-screen processing page.
  /// Whatever happens there, "Của tôi" is reloaded on return: even a failed
  /// or abandoned run may have created a recipe server-side.
  Future<void> _showVideoExtractionSheet() async {
    final request = await showModalBottomSheet<VideoExtractionRequest>(
      context: context,
      isScrollControlled: true,
      // Root navigator: on the tab's navigator, Android back exits the app.
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _VideoExtractionSheet(),
    );
    if (request == null || !mounted) return;
    final exit = await context.push<VideoExtractionExit>(RoutePaths.customerVideoExtraction, extra: request);
    if (!mounted) return;
    if (_isPersonalTab) {
      _load();
    } else {
      _tabs.index = 1; // listener reloads
    }
    if (exit == VideoExtractionExit.pickAnotherVideo) _showVideoExtractionSheet();
  }

  Future<void> _openFilters() async {
    final categories = await _recipeService.getCategories();
    if (!mounted) return;
    final result = await showFilterSheet(
      context,
      selected: _filters,
      groups: [
        FilterGroup(
          key: 'difficulty',
          title: 'Độ khó',
          options: [for (final d in RecipeDifficulty.values) (value: d, label: d.label)],
        ),
        if (categories.isNotEmpty)
          FilterGroup(
            key: 'category',
            title: 'Danh mục',
            options: [for (final c in categories) (value: c.id, label: c.name)],
          ),
        const FilterGroup(
          key: 'sort',
          title: 'Sắp xếp',
          columns: 2,
          defaultValue: _sortNewest,
          options: [(value: _sortNewest, label: 'Mới nhất'), (value: _sortOldest, label: 'Cũ nhất')],
        ),
        // Uses the allergens declared in the profile; no effect when none are.
        const FilterGroup(
          key: 'allergy',
          title: 'Dị ứng',
          columns: 2,
          defaultValue: _allergyShowAll,
          options: [
            (value: _allergyShowAll, label: 'Hiện tất cả'),
            (value: _allergyHideMine, label: 'Ẩn món tôi dị ứng'),
          ],
        ),
        // Off by default even for a vegetarian profile: only recipes whose
        // ingredients are all tagged count, which would hide most of them
        // until staff finish tagging.
        const FilterGroup(
          key: 'diet',
          title: 'Chế độ ăn',
          columns: 2,
          defaultValue: _dietShowAll,
          options: [
            (value: _dietShowAll, label: 'Hiện tất cả'),
            (value: _dietVegetarian, label: 'Chỉ món chay'),
          ],
        ),
      ],
    );
    if (result == null || !mounted) return;
    setState(() => _filters = result);
    _load();
  }

  void _clearFilters() {
    _searchTimer?.cancel();
    _search.clear();
    setState(() => _filters = {});
    _load();
  }

  Future<void> _toggleBookmark(Recipe recipe) async {
    try {
      final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
      if (!mounted) return;
      setState(() {
        _recipes = [
          for (final r in _recipes)
            if (r.id == recipe.id) r.copyWith(isBookmarked: isBookmarked) else r,
        ];
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể cập nhật công thức đã lưu.'))));
    }
  }

  /// Re-checks bookmark flags on the already-loaded [_recipes] against the
  /// server, for when the user comes back from the saved-recipes screen or a
  /// recipe detail screen having changed a bookmark there — see
  /// [RecipeService.refreshBookmarkedIds].
  Future<void> _syncBookmarkFlags() async {
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      setState(() {
        _recipes = [for (final r in _recipes) r.copyWith(isBookmarked: ids.contains(r.id))];
      });
    } catch (_) {
      // Not worth interrupting the list over a resync hiccup.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Công thức'),
        actions: [BookmarkIconButton(onReturn: _syncBookmarkFlags)],
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Hệ thống'),
            Tab(text: 'Của tôi'),
          ],
        ),
      ),
      floatingActionButton: _isPersonalTab
          ? FloatingActionButton.extended(
              onPressed: _recipeService.videoExtractionUnavailable
                  ? () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Tính năng trích xuất công thức từ video tạm thời chưa khả dụng.')),
                    )
                  : _showVideoExtractionSheet,
              backgroundColor: _recipeService.videoExtractionUnavailable ? AppColors.muted : null,
              foregroundColor: _recipeService.videoExtractionUnavailable ? AppColors.mutedForeground : null,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Trích xuất từ video'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Tìm công thức theo tên',
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _search,
                        builder: (context, value, _) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (value.text.isNotEmpty)
                              IconButton(icon: const Icon(Icons.close), tooltip: 'Xóa', onPressed: _clearSearch),
                            IconButton(icon: const Icon(Icons.search), tooltip: 'Tìm kiếm', onPressed: _applySearch),
                          ],
                        ),
                      ),
                    ),
                    textInputAction: TextInputAction.search,
                    onChanged: _onSearchChanged,
                    onSubmitted: (_) => _applySearch(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilterButton(activeCount: _filters.length, onPressed: _openFilters),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Semantics(
        label: 'Đang tải công thức',
        liveRegion: true,
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.base),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, _) => const RecipeCardSkeleton(),
        ),
      );
    }
    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          children: [
            SizedBox(
              height: 300,
              child: StateMessage.error(message: _error!, onRetry: _load),
            ),
          ],
        ),
      );
    }
    if (_recipes.isEmpty) {
      final isFiltering = _filters.isNotEmpty || _search.text.trim().isNotEmpty;
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          children: [
            SizedBox(
              height: 300,
              child: StateMessage(
                icon: _isPersonalTab && !isFiltering ? Icons.video_library_outlined : Icons.search_off,
                message: _isPersonalTab && !isFiltering
                    ? 'Bạn chưa có công thức cá nhân nào.\nHãy trích xuất từ video bằng AI.'
                    : 'Không tìm thấy công thức nào',
                actionLabel: isFiltering ? 'Xóa bộ lọc' : null,
                onAction: isFiltering ? _clearFilters : null,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.base),
        itemCount: _recipes.length + (_isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index >= _recipes.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.base),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final recipe = _recipes[index];
          return RecipeCard(
            recipe: recipe,
            onTap: () async {
              await context.push(RoutePaths.customerRecipeDetail, extra: recipe);
              if (!mounted) return;
              // A personal recipe may have been edited or deleted there.
              _isPersonalTab ? _load() : _syncBookmarkFlags();
            },
            onBookmarkTap: () => _toggleBookmark(recipe),
          );
        },
      ),
    );
  }
}

/// Picks a cooking video from the gallery, validates it client-side
/// ([VideoUploadLimits]) and confirms the points price, then pops with a
/// [VideoExtractionRequest]. Upload + AI run on
/// [CustomerVideoExtractionScreen], not here — a bottom sheet is too easy to
/// swipe away during a multi-minute paid request.
class _VideoExtractionSheet extends StatefulWidget {
  const _VideoExtractionSheet();

  @override
  State<_VideoExtractionSheet> createState() => _VideoExtractionSheetState();
}

class _VideoExtractionSheetState extends State<_VideoExtractionSheet> {
  final _picker = ImagePicker();
  final _loyaltyService = LoyaltyService();
  XFile? _video;
  String? _videoName;
  String? _sizeLabel;
  String? _error;

  /// Null while loading or if `GET /customers/me/loyalty` failed — non-critical,
  /// the card just doesn't render and nothing is blocked client-side (BE still
  /// answers 402 when points are short).
  LoyaltyBalance? _balance;

  /// Redraws while submitting is blocked by `EXTRACTION_BUSY`.
  Timer? _busyTicker;

  Duration get _busyRemaining => RecipeService().extractionBusyRemaining;

  bool get _hasEnoughPoints {
    final balance = _balance;
    return balance == null || balance.balance >= balance.recipeVideoPrice;
  }

  @override
  void initState() {
    super.initState();
    _loadBalance();
    if (_busyRemaining > Duration.zero) {
      _busyTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_busyRemaining == Duration.zero) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _busyTicker?.cancel();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    try {
      final balance = await _loyaltyService.getBalance();
      if (!mounted) return;
      setState(() => _balance = balance);
    } catch (_) {
      // Non-critical.
    }
  }

  Future<void> _openHistory() async {
    await context.push(RoutePaths.customerLoyaltyHistory);
    if (mounted) _loadBalance();
  }

  static const _pickerHint =
      'Không mở được video này (có thể video chưa được tải về máy từ Google Photos). '
      'Hãy tải video về máy rồi chọn lại, hoặc dùng nút "Chọn từ Tệp / Tải xuống".';

  /// Gallery route. A `null` result is the user cancelling — stay silent.
  Future<void> _pickVideo() async {
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      await _applyPicked(picked);
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = _pickerHint);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở thư viện video.');
    }
  }

  /// Fallback that bypasses Google Photos (Files / Downloads via SAF).
  Future<void> _pickFromFiles() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: VideoUploadLimits.allowedExtensions.toList(),
      );
      if (files.isEmpty || !mounted) return; // cancelled
      final file = files.first;
      final path = file.path;
      if (path == null) return;
      await _applyPicked(XFile(path, name: file.name));
    } on PlatformException {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở trình quản lý tệp. Hãy thử lại.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Không thể mở trình quản lý tệp.');
    }
  }

  Future<void> _applyPicked(XFile picked) async {
    final bytes = await picked.length();
    if (!mounted) return;
    // Android pickers can return a cache path without the original name.
    final name = picked.name.isNotEmpty ? picked.name : picked.path.split(RegExp(r'[/\\]')).last;
    final invalid = VideoUploadLimits.validate(fileName: name, bytes: bytes);
    setState(() {
      _video = invalid == null ? picked : null;
      _videoName = name;
      _sizeLabel = '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      _error = invalid;
    });
  }

  /// Last chance before points are spent — the BE has no idempotency key and
  /// keeps the points for a non-recipe video, so say so explicitly.
  Future<void> _confirmAndStart() async {
    final video = _video;
    if (video == null) return;
    final price = _balance?.recipeVideoPrice;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận dùng điểm'),
        content: Text(
          '${price == null ? 'Tính năng này tốn điểm thưởng.' : 'Tính năng này tốn $price điểm.'}\n\n'
          'Nếu video không phải hướng dẫn làm bánh, điểm sẽ không được hoàn. '
          'Điểm chỉ được hoàn khi AI hoặc hệ thống gặp lỗi.\n\n'
          '$aiRecipeNotice',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Đồng ý')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).pop(VideoExtractionRequest(path: video.path, fileName: _videoName!, price: price));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final video = _video;
    final price = _balance?.recipeVideoPrice;
    final busy = _busyRemaining > Duration.zero;
    final canPick = _hasEnoughPoints;
    return SafeArea(
      // Scrolls on short screens once an error line or the file card shows.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.base, 0, AppSpacing.base, AppSpacing.base),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Trích xuất công thức từ video',
                    style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'AI xem video và lưu thành công thức cá nhân gồm nguyên liệu, dụng cụ và các bước.',
              style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
            ),
            const SizedBox(height: AppSpacing.base),
            if (_balance != null) ...[
              _VideoPointsCard(balance: _balance!, onTap: _openHistory),
              const SizedBox(height: AppSpacing.md),
            ],
            if (video == null)
              _VideoDropZone(onTap: canPick ? _pickVideo : null)
            else
              _PickedVideoCard(name: _videoName!, sizeLabel: _sizeLabel!, onChange: canPick ? _pickVideo : null),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(_error!, style: theme.bodySmall?.copyWith(color: AppColors.destructive)),
            ],
            // Fallback that bypasses Google Photos — kept, but secondary.
            Center(
              child: TextButton(
                onPressed: canPick ? _pickFromFiles : null,
                child: Text.rich(
                  TextSpan(
                    text: 'Không thấy video? ',
                    style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                    children: [
                      TextSpan(
                        text: 'Chọn từ Tệp / Tải xuống',
                        style: TextStyle(
                          color: canPick ? AppColors.primary : AppColors.mutedForeground,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const _ExtractionNotes(),
            const SizedBox(height: AppSpacing.base),
            AppButton(
              label: busy
                  ? 'Hệ thống bận · thử lại sau ${(_busyRemaining.inSeconds / 60).ceil()} phút'
                  : (price == null ? 'Trích xuất công thức' : 'Trích xuất công thức · $price điểm'),
              onPressed: video != null && _hasEnoughPoints && !busy ? _confirmAndStart : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// `9905` -> `9.905`, same grouping as [formatVnd].
String _groupThousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Empty state of the video picker: a dashed drop-zone-style target with the
/// accepted formats and size limit underneath. Disabled when [onTap] is null.
class _VideoDropZone extends StatelessWidget {
  const _VideoDropZone({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final enabled = onTap != null;
    final color = enabled ? AppColors.primary : AppColors.mutedForeground;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Chọn video từ thư viện',
      excludeSemantics: true,
      child: Material(
        color: enabled ? AppColors.surfaceContainerLow : AppColors.muted,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: CustomPaint(
            painter: _DashedBorderPainter(color: enabled ? AppColors.primary.withValues(alpha: 0.5) : AppColors.border),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg, horizontal: AppSpacing.base),
              child: Column(
                children: [
                  Icon(Icons.video_library_outlined, size: 32, color: color),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Chọn video từ thư viện',
                    style: theme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'MP4, MOV, WebM · tối đa 100 MB',
                    style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 6.0;
    const gap = 4.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.lg)).deflate(0.75);
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => oldDelegate.color != color;
}

/// The chosen video: name, size and a "Đổi" action to pick another one.
class _PickedVideoCard extends StatelessWidget {
  const _PickedVideoCard({required this.name, required this.sizeLabel, required this.onChange});

  final String name;
  final String sizeLabel;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Icon(Icons.movie_outlined, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(sizeLabel, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
              ],
            ),
          ),
          TextButton(onPressed: onChange, child: const Text('Đổi')),
        ],
      ),
    );
  }
}

/// What to know before spending points, including that the AI result may be
/// wrong (repeated in the confirm dialog and the recipe page banner).
class _ExtractionNotes extends StatelessWidget {
  const _ExtractionNotes();

  static const _items = [
    (
      Icons.movie_filter_outlined,
      'Chỉ nhận video hướng dẫn làm bánh. Món mặn, đồ uống, bánh xèo, bánh canh, bánh cuốn không được hỗ trợ.',
    ),
    (Icons.schedule, 'Xử lý mất 30 giây đến vài phút, tùy độ dài video.'),
    (
      Icons.toll_outlined,
      'Điểm bị trừ khi bắt đầu xử lý. Hoàn điểm nếu hệ thống lỗi, không hoàn nếu video không phải hướng dẫn làm bánh.',
    ),
    (Icons.fact_check_outlined, 'Công thức do AI trích xuất có thể chưa chính xác, hãy kiểm tra kỹ trước khi làm theo.'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lưu ý', style: theme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
          for (final (icon, text) in _items) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 16, color: AppColors.mutedForeground),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(text, style: theme.bodySmall)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Balance + price of one video extraction (`recipeVideoPrice` straight from
/// the API — never hard-coded). Tapping opens the points history.
class _VideoPointsCard extends StatelessWidget {
  const _VideoPointsCard({required this.balance, required this.onTap});

  final LoyaltyBalance balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final enough = balance.balance >= balance.recipeVideoPrice;
    final price = balance.recipeVideoPrice;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          const Icon(Icons.toll_outlined, color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: 'Số dư ',
                    style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
                    children: [
                      TextSpan(
                        text: '${_groupThousands(balance.balance)} điểm',
                        style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (!enough)
                  Text(
                    'Cần thêm ${_groupThousands(price - balance.balance)} điểm',
                    style: theme.bodySmall?.copyWith(color: AppColors.destructive),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
            decoration: BoxDecoration(
              color: (enough ? AppColors.primary : AppColors.destructive).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(
              '−${_groupThousands(price)} điểm',
              style: theme.labelMedium?.copyWith(
                color: enough ? AppColors.primary : AppColors.destructive,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          const Icon(Icons.chevron_right, color: AppColors.mutedForeground),
        ],
      ),
    );
  }
}
