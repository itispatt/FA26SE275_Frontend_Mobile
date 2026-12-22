import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/difficulty_style.dart';
import '../../../../shared/widgets/rating_bar.dart';
import '../../../../shared/widgets/recipe_video_player.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../../../shared/widgets/step_card.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/interaction_history_service.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/api/recipe_service.dart';
import '../../data/models/recipe_video_extraction_models.dart';
import '../../domain/entities/comment.dart';
import '../../domain/entities/recipe.dart';
import '../widgets/extraction_warning.dart';
import '../widgets/quality_source.dart';
import '../widgets/recipe_source_card.dart';
import '../../../../core/network/api_error_messages.dart';

/// Route `extra` for [RoutePaths.customerRecipeDetail] when the caller already
/// holds the full `GET /recipes/{id}` payload (e.g. the AI suggestion screen,
/// which fetches it to draw its cards) — the detail screen then skips its
/// own fetch. Pass a plain [Recipe] (list summary) or a recipe id `String`
/// otherwise.
class FullRecipeDetail {
  const FullRecipeDetail(this.recipe, {this.quality, this.fromVideoExtraction = false});

  final Recipe recipe;

  /// Already known (the video-extraction job result) — skips fetching it.
  final RecipeQuality? quality;

  /// Opened right after a video extraction finished: shows the "AI made
  /// this" reminder even when there are no warnings.
  final bool fromVideoExtraction;
}

class CustomerRecipeDetailScreen extends StatefulWidget {
  const CustomerRecipeDetailScreen({
    super.key,
    this.recipe,
    this.recipeId,
    this.hasFullDetail = false,
    this.initialQuality,
    this.fromVideoExtraction = false,
  }) : assert(recipe != null || recipeId != null);

  /// Opened from a route `extra`: a [Recipe], a [FullRecipeDetail] or a
  /// recipe id `String` (e.g. from a notification, where only the id is known).
  factory CustomerRecipeDetailScreen.fromExtra(Object? extra) {
    return switch (extra) {
      FullRecipeDetail(:final recipe, :final quality, :final fromVideoExtraction) => CustomerRecipeDetailScreen(
        recipe: recipe,
        hasFullDetail: true,
        initialQuality: quality,
        fromVideoExtraction: fromVideoExtraction,
      ),
      Recipe recipe => CustomerRecipeDetailScreen(recipe: recipe),
      String id => CustomerRecipeDetailScreen(recipeId: id),
      _ => throw ArgumentError('Unsupported recipe detail extra: $extra'),
    };
  }

  /// Summary (or full detail, see [hasFullDetail]) shown immediately; null
  /// when only [recipeId] is known — the screen then shows a loader until
  /// `GET /recipes/{id}` returns.
  final Recipe? recipe;
  final String? recipeId;

  /// [recipe] already carries tools/ingredients/steps — skip `GET /recipes/{id}`.
  final bool hasFullDetail;

  /// See [FullRecipeDetail.quality] / [FullRecipeDetail.fromVideoExtraction].
  final RecipeQuality? initialQuality;
  final bool fromVideoExtraction;

  String get id => recipe?.id ?? recipeId!;

  @override
  State<CustomerRecipeDetailScreen> createState() => _CustomerRecipeDetailScreenState();
}

class _CustomerRecipeDetailScreenState extends State<CustomerRecipeDetailScreen> {
  final _productService = ProductService();
  final _recipeService = RecipeService();
  final _interactionService = InteractionHistoryService();
  bool _viewRecorded = false;
  bool _exportingPdf = false;
  final _comment = TextEditingController();
  /// Stars currently picked in the form; [_savedRating] is the score the
  /// backend has (0 = not rated yet). They differ until the form is sent.
  int _myRating = 0;
  int _savedRating = 0;
  bool _submittingReview = false;
  Map<int, int> _ratingBreakdown = const {};
  late Recipe _recipe;
  List<Comment> _comments = const [];
  bool _commentsLoading = true;
  bool _commentsError = false;
  bool _detailLoading = true;

  /// Recorded when the recipe was extracted from a video (owner only).
  late RecipeQuality _quality = widget.initialQuality ?? RecipeQuality.empty;

  /// False only while opened by id and the first `GET /recipes/{id}` hasn't
  /// returned yet — [_recipe] is unset until then.
  bool _ready = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final initial = widget.recipe;
    if (initial == null) {
      _loadDetail();
      return;
    }
    _recipe = initial;
    _ready = true;
    _detailLoading = !widget.hasFullDetail;
    if (_detailLoading) _loadDetail();
    _loadExtras();
  }

  /// Ratings, comments and bookmark state — all keyed on [_recipe], so only
  /// started once it's set.
  void _loadExtras() {
    // A PERSONAL recipe has no reviews tab and can't be bookmarked; the BE
    // answers its comments with 404 `RECIPE_NOT_PUBLISHED`, so skip them all.
    if (_recipe.isPersonal) {
      _commentsLoading = false;
    } else {
      _loadRating();
      _loadComments();
      _syncBookmark();
    }
    _loadQuality();
  }

  /// Quality recorded when the recipe was extracted from a video — the
  /// service only asks for the viewer's own recipes and returns an empty one
  /// on any failure, so this never surfaces an error. Always fetched, even
  /// after an extraction: only this endpoint returns `sources`.
  Future<void> _loadQuality() async {
    final quality = await _recipeService.getExtractionQuality(_recipe);
    if (!mounted || !quality.hasContent) return;
    setState(() => _quality = quality);
  }

  /// Reports this screen opening as a "view" to the recommendation backend,
  /// once per screen instance. Done here rather than in [initState] because
  /// reading [AuthScope] needs an inherited-widget lookup. Guests are skipped
  /// (the endpoint would 401); the backend de-duplicates repeat views.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_viewRecorded) return;
    if (!AuthScope.of(context).isAuthenticated) return;
    _viewRecorded = true;
    _interactionService.recordView(widget.id, recommId: widget.recipe?.recommId);
  }

  /// The recipe passed in via navigation usually comes from
  /// `GET /recipes/search` / recommendations, whose `RecipeSummaryResponse`
  /// has no tools/ingredients/steps — fetch the full `RecipeResponse` from
  /// `GET /recipes/{id}`. Bookmark state and `recommId` are kept from the
  /// current [_recipe] ([_syncBookmark] may already have corrected the
  /// former; the latter only exists on recommendation results). When opened
  /// by id this is the first load: it sets [_recipe] and then starts
  /// [_loadExtras].
  Future<void> _loadDetail() async {
    try {
      final detail = await _recipeService.getById(widget.id);
      if (!mounted) return;
      final firstLoad = !_ready;
      setState(() {
        _recipe = firstLoad ? detail : detail.copyWith(isBookmarked: _recipe.isBookmarked, recommId: _recipe.recommId);
        _ready = true;
        _detailLoading = false;
      });
      if (firstLoad) _loadExtras();
    } catch (e) {
      if (!mounted) return;
      if (!_ready) {
        setState(() => _loadError = displayErrorMessage(e, fallback: 'Không thể tải công thức.'));
        return;
      }
      setState(() => _detailLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể tải lại công thức.'))));
    }
  }

  /// Downloads the PDF to the temp directory and opens the share sheet, from
  /// which the customer can save or send it.
  Future<void> _exportPdf() async {
    final messenger = ScaffoldMessenger.of(context);
    // iPad anchors the share popover to this rect.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _exportingPdf = true);
    messenger.showSnackBar(const SnackBar(content: Text('Đang tạo PDF…')));
    try {
      final pdf = await _recipeService.exportRecipePdf(_recipe.id);
      final dir = await getTemporaryDirectory();
      final file = await File('${dir.path}/${pdf.fileName}').writeAsBytes(pdf.bytes);
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')], sharePositionOrigin: origin),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể xuất PDF.'))));
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  /// Full-screen loader / error for the open-by-id case, before [_recipe] exists.
  Widget _buildNotReady() {
    final error = _loadError;
    return Scaffold(
      appBar: AppBar(),
      body: error == null
          ? const _RecipeDetailSkeleton()
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error, textAlign: TextAlign.center),
                    const SizedBox(height: AppSpacing.base),
                    AppButton(
                      label: 'Thử lại',
                      onPressed: () {
                        setState(() => _loadError = null);
                        _loadDetail();
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// The recipe passed in via navigation can have a stale `isBookmarked`
  /// (e.g. opened from a list that hasn't refreshed since the user
  /// (un)bookmarked it elsewhere) — re-check against the server so the
  /// first tap on the bookmark icon reflects what's displayed instead of
  /// silently correcting a mismatch behind the scenes.
  Future<void> _syncBookmark() async {
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      final isBookmarked = ids.contains(_recipe.id);
      if (isBookmarked != _recipe.isBookmarked) {
        setState(() => _recipe = _recipe.copyWith(isBookmarked: isBookmarked));
      }
    } catch (_) {
      // Keep whatever bookmark state the recipe already carried.
    }
  }

  /// A comment-loading hiccup shouldn't interrupt browsing the rest of the
  /// recipe, so a failure only flips [_commentsError] — the reviews tab then
  /// shows an inline error with "Thử lại" instead of a misleading empty list.
  Future<void> _loadComments() async {
    try {
      final comments = await _recipeService.getComments(_recipe.id);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _commentsLoading = false;
        _commentsError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _commentsLoading = false;
        _commentsError = true;
      });
    }
  }

  void _retryComments() {
    setState(() {
      _commentsLoading = true;
      _commentsError = false;
    });
    _loadComments();
  }

  /// The recipe passed in from the list card has a default/unset [Recipe.rating]
  /// (the search endpoint doesn't return one) — fetch the real average/count/
  /// breakdown and the signed-in customer's own score from `/recipe-ratings`.
  Future<void> _loadRating() async {
    try {
      final results = await Future.wait([
        _recipeService.getRatingStats(_recipe.id),
        _recipeService.getMyRating(_recipe.id),
      ]);
      if (!mounted) return;
      final stats = results[0] as RecipeRatingStats;
      final mine = results[1] as MyRecipeRating?;
      setState(() {
        _recipe = _recipe.copyWith(rating: stats.rating);
        _ratingBreakdown = stats.breakdown;
        _savedRating = mine?.score ?? 0;
        // Don't overwrite stars the user already picked while this loaded.
        if (_myRating == 0) _myRating = _savedRating;
      });
    } catch (_) {
      // Keep whatever rating the recipe already carried; not worth failing
      // the whole screen over.
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  /// PERSONAL recipes only (the owner's own). Customers can't edit a recipe
  /// on mobile — only delete it — so this leaves the screen on success.
  Future<void> _deleteRecipe() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa công thức?'),
        content: const Text('Công thức cá nhân này sẽ bị xóa vĩnh viễn. Điểm đã dùng để trích xuất sẽ không được hoàn.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.destructive),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _recipeService.deleteRecipe(_recipe.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xóa công thức')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể xóa công thức.'))));
    }
  }

  Future<void> _addIngredientToCart(String productId) async {
    final product = await _productService.getById(productId);
    if (!mounted) return;
    CartScope.of(context).addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  /// Submits the star rating (only if it differs from the saved one) and
  /// posts the comment text (if any) as a new top-level comment — both live
  /// in the same "Đánh giá của bạn" form, but are two independent backend
  /// calls. [_submittingReview] guards against a double tap posting twice.
  Future<void> _submitReview() async {
    if (_submittingReview) return;
    final content = _comment.text.trim();
    final ratingChanged = _myRating >= 1 && _myRating != _savedRating;
    if (!ratingChanged && content.isEmpty) return;
    setState(() => _submittingReview = true);
    try {
      if (ratingChanged) {
        await _recipeService.submitRating(_recipe.id, _myRating, recommId: _recipe.recommId);
        // Saved now, so a retry after a failed comment won't resend the score.
        _savedRating = _myRating;
        final stats = await _recipeService.getRatingStats(_recipe.id);
        if (!mounted) return;
        setState(() {
          _recipe = _recipe.copyWith(rating: stats.rating);
          _ratingBreakdown = stats.breakdown;
        });
      }
      if (content.isNotEmpty) {
        await _recipeService.createComment(_recipe.id, content);
        _comment.clear();
        await _loadComments();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(content.isEmpty ? 'Đã cập nhật đánh giá' : 'Đã đăng đánh giá')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể đăng đánh giá.'))));
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  /// Reply/edit/delete return whether the call succeeded, so the reviews tab
  /// can keep its spinner up until then and keep the typed text on failure.
  Future<bool> _postReply(String parentId, String content) async {
    try {
      await _recipeService.createComment(_recipe.id, content, parentId: parentId);
      await _loadComments();
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể gửi phản hồi.'))));
      return false;
    }
  }

  Future<bool> _editComment(Comment comment, String content) async {
    try {
      await _recipeService.updateComment(comment.id, content);
      await _loadComments();
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể sửa bình luận.'))));
      return false;
    }
  }

  Future<bool> _deleteComment(Comment comment) async {
    try {
      await _recipeService.deleteComment(comment.id);
      await _loadComments();
      return true;
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể xóa bình luận.'))));
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return _buildNotReady();
    final recipe = _recipe;
    final theme = Theme.of(context).textTheme;
    final warnings = RecipeExtractionWarnings(
      _quality.warnings,
      ingredientIds: {for (final i in recipe.ingredients) i.id},
    );

    // A PERSONAL recipe is private to its owner — nobody else can rate or
    // comment on it, so the reviews tab would only ever be empty.
    final showReviews = !recipe.isPersonal;

    return DefaultTabController(
      length: showReviews ? 3 : 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(recipe.title),
          actions: [
            if (AuthScope.of(context).isAuthenticated)
              IconButton(
                icon: _exportingPdf
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.picture_as_pdf_outlined),
                tooltip: 'Tải PDF',
                onPressed: _exportingPdf ? null : _exportPdf,
              ),
            if (recipe.isPersonal)
              IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xóa công thức', onPressed: _deleteRecipe)
            // The BE refuses to bookmark a PERSONAL recipe, even the owner's own.
            else
              IconButton(
                icon: Icon(recipe.isBookmarked ? Icons.bookmark : Icons.bookmark_border),
                onPressed: () async {
                  try {
                    final isBookmarked = await _recipeService.toggleBookmark(recipe.id, recommId: recipe.recommId);
                    if (!mounted) return;
                    setState(() => _recipe = recipe.copyWith(isBookmarked: isBookmarked));
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể cập nhật công thức đã lưu.'))));
                  }
                },
                tooltip: recipe.isBookmarked ? 'Bỏ lưu' : 'Lưu',
              ),
          ],
        ),
        // The media slot scrolls away with the page; only the tab bar stays
        // pinned under the AppBar once it reaches it.
        body: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            // Media slot shared by every tab: the guide video when there is
            // one (cover image as its poster), otherwise the single cover
            // image in the same 16:9 frame. Step photos stay with their step
            // in the instructions tab.
            if (recipe.videoUrl != null || recipe.thumbnailUrl != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, AppSpacing.xs),
                  child: recipe.videoUrl != null
                      ? RecipeVideoPlayer(videoUrl: recipe.videoUrl!, thumbnailUrl: recipe.thumbnailUrl)
                      : _CoverImage(url: recipe.thumbnailUrl!),
                ),
              ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedTabBarDelegate(
                background: Theme.of(context).scaffoldBackgroundColor,
                tabBar: TabBar(
                  tabs: [
                    const Tab(text: 'Nguyên liệu'),
                    const Tab(text: 'Hướng dẫn'),
                    if (showReviews) const Tab(text: 'Đánh giá'),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _IngredientsTab(
                recipe: recipe,
                textTheme: theme,
                onAddToCart: _addIngredientToCart,
                detailLoading: _detailLoading,
                warnings: warnings,
                fromVideoExtraction: widget.fromVideoExtraction,
                quality: _quality,
              ),
              _InstructionsTab(
                recipe: recipe,
                detailLoading: _detailLoading,
                warnings: warnings,
                quality: _quality,
                fromVideo: widget.fromVideoExtraction || _quality.hasContent,
              ),
              if (showReviews)
                _ReviewsTab(
                  recipe: recipe,
                  ratingBreakdown: _ratingBreakdown,
                  commentController: _comment,
                  myRating: _myRating,
                  savedRating: _savedRating,
                  onRatingChanged: (value) => setState(() => _myRating = value),
                  onSubmit: _submitReview,
                  submitting: _submittingReview,
                  comments: _comments,
                  commentsLoading: _commentsLoading,
                  commentsError: _commentsError,
                  onRetryComments: _retryComments,
                  onReply: _postReply,
                  onEdit: _editComment,
                  onDelete: _deleteComment,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps the [TabBar] stuck under the AppBar while the page scrolls.
class _PinnedTabBarDelegate extends SliverPersistentHeaderDelegate {
  const _PinnedTabBarDelegate({required this.tabBar, required this.background});

  final TabBar tabBar;
  final Color background;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ColoredBox(color: background, child: tabBar);
  }

  @override
  bool shouldRebuild(_PinnedTabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar || background != oldDelegate.background;
}

class _IngredientsTab extends StatelessWidget {
  const _IngredientsTab({
    required this.recipe,
    required this.textTheme,
    required this.onAddToCart,
    required this.detailLoading,
    required this.warnings,
    required this.fromVideoExtraction,
    required this.quality,
  });

  final Recipe recipe;
  final TextTheme textTheme;
  final ValueChanged<String> onAddToCart;
  final bool detailLoading;
  final RecipeExtractionWarnings warnings;
  final bool fromVideoExtraction;

  /// Its `summary` feeds the source card, its `sources` each row's origin.
  final RecipeQuality quality;

  @override
  Widget build(BuildContext context) {
    final theme = textTheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        // The AppBar truncates long titles to one line — show it in full here.
        Text(recipe.title, style: theme.titleLarge),
        if (recipe.description.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(recipe.description, style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground)),
        ],
        if (recipe.vegetarianStatus != null || recipe.hasMyAllergens) ...[
          const SizedBox(height: AppSpacing.sm),
          // Same order as the list card: allergen first, then vegetarian.
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (recipe.hasMyAllergens) const _MyAllergenChip(),
              if (recipe.vegetarianStatus case final status?) _VegetarianBadge(status: status),
            ],
          ),
        ],
        // Right after extraction, or whenever the BE recorded a quality report.
        if (!detailLoading && (fromVideoExtraction || quality.hasContent)) ...[
          const SizedBox(height: AppSpacing.md),
          const ExtractionSummaryBanner(),
        ],
        if (quality.summary case final summary? when !detailLoading) ...[
          const SizedBox(height: AppSpacing.md),
          RecipeSourceCard(summary: summary, servingsSource: sourceValueLabel(quality.source('SERVINGS'))),
        ],
        const SizedBox(height: AppSpacing.base),
        _RecipeStats(recipe: recipe),
        const SizedBox(height: AppSpacing.md),
        if (recipe.isPersonal) const _PersonalRecipeNotice() else _AuthorCard(recipe: recipe),
        const SizedBox(height: AppSpacing.lg),
        _SectionHeader(
          title: 'Nguyên liệu',
          count: detailLoading ? null : recipe.ingredients.length,
          subtitle: 'Cho ${recipe.servings} phần ăn',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.xs),
          child: detailLoading
              ? const _IngredientRowsSkeleton()
              : recipe.ingredients.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.base),
                  child: Text(
                    'Chưa có nguyên liệu.',
                    style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < recipe.ingredients.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _IngredientRow(
                        ingredient: recipe.ingredients[i],
                        warnings: warnings.forIngredient(recipe.ingredients[i].id),
                        source: quality.source('INGREDIENT_QUANTITY', recipeIngredientId: recipe.ingredients[i].id),
                        onAddToCart: onAddToCart,
                      ),
                    ],
                  ],
                ),
        ),
        if (!detailLoading) ...[
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Chất gây dị ứng', count: recipe.allergens.length),
          const SizedBox(height: AppSpacing.sm),
          _AllergenList(allergens: recipe.allergens, mine: recipe.myAllergenWarnings),
        ],
        if (!detailLoading && recipe.tools.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _SectionHeader(title: 'Dụng cụ', count: recipe.tools.length),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final tool in recipe.tools)
                _ToolChip(label: tool),
            ],
          ),
        ],
      ],
    );
  }
}

/// Single cover image in the pinned media slot when the recipe has no video —
/// same 16:9 rounded frame as [RecipeVideoPlayer] so the layout is identical.
class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            color: AppColors.muted,
            child: const Icon(Icons.broken_image_outlined, size: 32, color: AppColors.mutedForeground),
          ),
        ),
      ),
    );
  }
}

/// Four-column summary: difficulty, prep, bake and servings — value large,
/// label small, so the key numbers read at a glance. A video extraction may
/// leave a time unknown: "Chưa rõ" then, never 0.
class _RecipeStats extends StatelessWidget {
  const _RecipeStats({required this.recipe});

  static const _unknown = 'Chưa rõ';

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final items = [
      // Difficulty uses its level's icon + color, same as on the recipe card.
      (DifficultyBars(difficulty: recipe.difficulty, size: 20), recipe.difficulty.label, 'Độ khó'),
      (
        const Icon(Icons.schedule, size: 20, color: AppColors.primary),
        recipe.hasPrepTime ? '${recipe.prepTimeMinutes} phút' : _unknown,
        'Chuẩn bị',
      ),
      (
        const Icon(Icons.local_fire_department_outlined, size: 20, color: AppColors.primary),
        recipe.hasBakeTime ? '${recipe.bakeTimeMinutes} phút' : _unknown,
        'Nấu',
      ),
      (const Icon(Icons.people_outline, size: 20, color: AppColors.primary), '${recipe.servings}', 'Phần ăn'),
    ];
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const VerticalDivider(width: 1, indent: AppSpacing.xs, endIndent: AppSpacing.xs),
              Expanded(
                child: Column(
                  children: [
                    items[i].$1,
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      items[i].$2,
                      // "Chưa rõ" in plain grey so real numbers stand out.
                      style: items[i].$2 == _unknown
                          ? theme.titleSmall?.copyWith(color: AppColors.mutedForeground, fontWeight: FontWeight.w400)
                          : theme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                    ),
                    Text(items[i].$3, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tappable author card leading to the baker's profile — the chevron makes
/// it obvious it navigates somewhere.
class _AuthorCard extends StatelessWidget {
  const _AuthorCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => context.push(RoutePaths.customerBakerStaffProfile, extra: recipe),
      child: Row(
        children: [
          UserAvatar(avatarUrl: recipe.bakerStaffAvatarUrl, radius: 20),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Công thức của', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                Text(
                  recipe.bakerStaffName,
                  style: theme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    RatingBar(value: recipe.rating.average),
                    const SizedBox(width: 4),
                    Text(
                      '${recipe.rating.average.toStringAsFixed(1)} (${recipe.rating.count})',
                      style: theme.bodySmall,
                    ),
                  ],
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

/// Section title with an optional item count and a muted subtitle line.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.count, this.subtitle});

  final String title;
  final int? count;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(title, style: theme.titleLarge),
            if (count != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Text('($count)', style: theme.titleMedium?.copyWith(color: AppColors.mutedForeground)),
            ],
          ],
        ),
        if (subtitle != null) Text(subtitle!, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
      ],
    );
  }
}

/// Name on the left (with any video-extraction warnings under it), quantity
/// right-aligned and bold so amounts line up for quick scanning.
///
/// Every row is one line: a status chip after the name (see
/// [IngredientStatusChip]) sums up its warnings and source; tapping the row
/// shows them. An unknown amount (only a video extraction can produce one:
/// manual recipes require a quantity) reads "Chưa rõ". Which steps lack an
/// amount is marked on the instructions tab. Where the amount came from in
/// the video stays hidden behind a "Nguồn" chip by the name: tap the row to
/// show or hide it.
class _IngredientRow extends StatefulWidget {
  const _IngredientRow({required this.ingredient, required this.onAddToCart, this.warnings = const [], this.source});

  final RecipeIngredient ingredient;
  final ValueChanged<String> onAddToCart;
  final List<RecipeQualityWarning> warnings;

  /// Where a video-extracted amount came from.
  final RecipeQualitySource? source;

  @override
  State<_IngredientRow> createState() => _IngredientRowState();
}

class _IngredientRowState extends State<_IngredientRow> {
  bool _showSource = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final ingredient = widget.ingredient;
    final warnings = widget.warnings;
    final productId = ingredient.productId;
    final sourceText = sourceValueLabel(widget.source);
    final estimated = widget.source?.source == 'ESTIMATED';
    final status = ingredientStatus(warnings, widget.source);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Amount stays on the name's line; details run full width below.
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(ingredient.name, style: theme.bodyMedium),
                    if (status != null) IngredientStatusChip(status: status, open: _showSource),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                ingredient.quantity ?? 'Chưa rõ',
                // "Chưa rõ" in plain grey so real amounts stand out.
                style: ingredient.quantity == null
                    ? theme.bodyMedium?.copyWith(color: AppColors.mutedForeground)
                    : theme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (productId != null)
                IconButton(
                  onPressed: () => widget.onAddToCart(productId),
                  icon: const Icon(Icons.add_shopping_cart_outlined, size: 20, color: AppColors.primary),
                  tooltip: 'Thêm vào giỏ',
                ),
            ],
          ),
          // Opened: warnings first (what to check), then where the amount came from.
          if (_showSource) ...[
            for (final warning in warnings) ...[
              const SizedBox(height: AppSpacing.xs),
              CompactWarningLine(warning: warning),
            ],
            if (sourceText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              SourceNote(text: sourceText, estimated: estimated),
            ],
          ],
        ],
      ),
    );
    if (status == null) return row;
    return Semantics(
      button: true,
      expanded: _showSource,
      hint: _showSource ? 'Ẩn chi tiết' : 'Xem chi tiết lượng',
      child: InkWell(onTap: () => setState(() => _showSource = !_showSource), child: row),
    );
  }
}

/// Red chip saying the recipe has one of the customer's declared allergens.
/// Same fixed text as the list card's badge, so it keeps its width while
/// the detail loads (the names arrive later and would push the next tag to
/// a new line); the names are in red in the "Chất gây dị ứng" section.
class _MyAllergenChip extends StatelessWidget {
  const _MyAllergenChip();

  @override
  Widget build(BuildContext context) {
    return const StatusToneBadge(
      label: 'Có chất bạn dị ứng',
      icon: Icons.warning_amber_rounded,
      tone: StatusTone.danger,
    );
  }
}

/// Unlike the list card, the detail also says when the recipe isn't
/// vegetarian or when that can't be told yet.
class _VegetarianBadge extends StatelessWidget {
  const _VegetarianBadge({required this.status});

  final VegetarianStatus status;

  @override
  Widget build(BuildContext context) => switch (status) {
    VegetarianStatus.vegetarian => const StatusToneBadge(
      label: 'Món chay',
      icon: Icons.eco_outlined,
      tone: StatusTone.success,
    ),
    VegetarianStatus.nonVegetarian => const StatusToneBadge(
      label: 'Có nguyên liệu không chay',
      icon: Icons.info_outline,
      tone: StatusTone.neutral,
    ),
    VegetarianStatus.unknown => const StatusToneBadge(
      label: 'Chưa đủ thông tin ăn chay',
      icon: Icons.help_outline,
      tone: StatusTone.neutral,
    ),
  };
}

/// Every allergen the recipe contains, the customer's own ones in red, plus
/// a reminder that the data comes from staff tagging and may be incomplete.
class _AllergenList extends StatelessWidget {
  const _AllergenList({required this.allergens, required this.mine});

  final List<Allergen> allergens;
  final List<Allergen> mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final mineIds = mine.map((a) => a.id).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (allergens.isEmpty)
          Text('Chưa có thông tin dị ứng cho món này.', style: theme.bodyMedium)
        else
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final allergen in allergens)
                StatusToneBadge(
                  label: allergen.name,
                  icon: mineIds.contains(allergen.id) ? Icons.warning_amber_rounded : Icons.info_outline,
                  tone: mineIds.contains(allergen.id) ? StatusTone.danger : StatusTone.warning,
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Thông tin dị ứng có thể chưa đầy đủ, hãy kiểm tra thành phần trước khi làm.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
        ),
      ],
    );
  }
}

/// Grey outlined chip: plain information, not tappable, so it stays out of
/// the terracotta "tappable" color. Catalog status (approved vs. still
/// AI-created) isn't shown — it doesn't matter to the customer.
class _ToolChip extends StatelessWidget {
  const _ToolChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    const color = AppColors.mutedForeground;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.border),
        color: AppColors.surfaceContainerLow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.handyman_outlined, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Replaces the "Bởi `baker`" row for a PERSONAL recipe (the author is the
/// viewer themself).
class _PersonalRecipeNotice extends StatelessWidget {
  const _PersonalRecipeNotice();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      // Grey: plain information, not an alert or an action.
      child: StatusToneBadge(
        label: 'Công thức cá nhân · chỉ mình bạn thấy',
        icon: Icons.lock_outline,
        tone: StatusTone.neutral,
      ),
    );
  }
}

class _InstructionsTab extends StatelessWidget {
  const _InstructionsTab({
    required this.recipe,
    required this.detailLoading,
    required this.warnings,
    required this.quality,
    required this.fromVideo,
  });

  final Recipe recipe;
  final bool detailLoading;
  final RecipeExtractionWarnings warnings;
  final RecipeQuality quality;

  /// Extracted from a video: a step without a duration is then marked.
  final bool fromVideo;

  /// The most severe warning of this ingredient for [stepNumber]; otherwise
  /// "Chưa rõ lượng" when the step gives neither an amount nor a note (only
  /// a video extraction can leave it null). A note ("2 chén") is already in
  /// the chip's label.
  Widget? _ingredientMarker(RecipeStepItem item, int stepNumber) {
    final list = warnings.forStepIngredient(item.recipeIngredientId, stepNumber);
    final severity = worstSeverity(list);
    if (severity != null) {
      final worst = list.firstWhere((w) => w.severity == severity);
      return ExtractionWarningBadge(severity: severity, label: worst.chipLabel);
    }
    if (item.quantity == null && item.note == null) {
      return const ExtractionWarningBadge(severity: WarningSeverity.info, label: 'Chưa rõ lượng');
    }
    return null;
  }

  /// Where in the video [step] is, and where its duration and amounts came
  /// from; null when nothing was recorded.
  Widget? _sourcePanel(RecipeStep step) {
    final number = step.stepNumber;
    final header = stepInstructionLabel(quality.source('STEP_INSTRUCTION', step: number));
    final details = <(String, String)>[
      if (sourceValueLabel(quality.source('STEP_DURATION', step: number)) case final text?) ('Thời gian', text),
      for (final item in step.ingredients)
        if (sourceValueLabel(
              quality.source('STEP_INGREDIENT_QUANTITY', recipeIngredientId: item.recipeIngredientId, step: number),
            )
            case final text?)
          (item.name, text),
    ];
    if (header == null && details.isEmpty) return null;
    return StepSourcePanel(header: header, details: details);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final steps = [...recipe.steps]..sort((a, b) => a.stepNumber.compareTo(b.stepNumber));
    final totalMinutes = steps.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    final estimatedTimeSteps = warnings.estimatedTimeSteps;
    final totalTimeMismatches = warnings.totalTimeMismatches;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        _SectionHeader(
          title: 'Hướng dẫn',
          count: detailLoading ? null : steps.length,
          subtitle: detailLoading || totalMinutes == 0 ? null : 'Tổng khoảng $totalMinutes phút thực hiện',
        ),
        // Right under the total it is about.
        if (!detailLoading)
          for (final warning in totalTimeMismatches) ...[
            const SizedBox(height: AppSpacing.xs),
            CompactWarningLine(warning: warning),
          ],
        const SizedBox(height: AppSpacing.base),
        if (detailLoading)
          const _StepsSkeleton()
        else if (steps.isEmpty)
          Text('Chưa có hướng dẫn.', style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground))
        else
          for (var i = 0; i < steps.length; i++)
            StepCard(
              step: steps[i],
              isLast: i == steps.length - 1,
              ingredientMarker: (item) => _ingredientMarker(item, steps[i].stepNumber),
              sourceInfo: _sourcePanel(steps[i]),
              durationMarker: fromVideo && !steps[i].hasDuration
                  ? const ExtractionWarningBadge(severity: WarningSeverity.info, label: 'Chưa rõ thời gian')
                  // AI-estimated duration: amber with a sparkle, not a plain pill.
                  : steps[i].hasDuration && estimatedTimeSteps.contains(steps[i].stepNumber)
                  ? ExtractionWarningBadge(severity: WarningSeverity.high, label: '${steps[i].durationMinutes} phút')
                  : null,
            ),
      ],
    );
  }
}

class _ReviewsTab extends StatefulWidget {
  const _ReviewsTab({
    required this.recipe,
    required this.ratingBreakdown,
    required this.commentController,
    required this.myRating,
    required this.onRatingChanged,
    required this.onSubmit,
    required this.savedRating,
    required this.submitting,
    required this.comments,
    required this.commentsLoading,
    required this.commentsError,
    required this.onRetryComments,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
  });

  final Recipe recipe;

  /// Score (1-5) -> how many ratings had that score, from
  /// [RecipeService.getRatingStats] — the backend has no breakdown endpoint.
  final Map<int, int> ratingBreakdown;
  final TextEditingController commentController;

  /// Stars picked in the form vs. the score already saved on the backend
  /// (0 = none); they differ until the form is sent.
  final int myRating;
  final int savedRating;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;
  final bool submitting;
  final List<Comment> comments;
  final bool commentsLoading;
  final bool commentsError;
  final VoidCallback onRetryComments;
  final Future<bool> Function(String parentId, String content) onReply;
  final Future<bool> Function(Comment comment, String content) onEdit;
  final Future<bool> Function(Comment comment) onDelete;

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  String? _replyingToId;
  String? _editingId;
  final _reply = TextEditingController();
  final _edit = TextEditingController();

  /// Comment whose reply/edit/delete call is in flight: its "Gửi"/"Lưu"
  /// button spins and its menu is hidden, so a double tap can't send twice.
  String? _busyId;

  @override
  void dispose() {
    _reply.dispose();
    _edit.dispose();
    super.dispose();
  }

  int _countAll(List<Comment> comments) => comments.fold(0, (sum, c) => sum + 1 + _countAll(c.replies));

  /// Runs one comment action with [_busyId] set; returns whether it worked.
  Future<bool> _runBusy(String commentId, Future<bool> Function() action) async {
    if (_busyId != null) return false;
    setState(() => _busyId = commentId);
    try {
      return await action();
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  String _ratingStatus() {
    final picked = widget.myRating;
    final saved = widget.savedRating;
    if (picked == 0) return 'Chạm vào sao để chấm điểm';
    if (picked == saved) return 'Bạn đã chấm $saved/5 · chạm để đổi';
    return 'Đã chọn $picked/5 · chưa gửi';
  }

  Widget _reviewForm(TextTheme theme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Đánh giá của bạn', style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            _ratingStatus(),
            style: theme.bodySmall?.copyWith(
              color: widget.myRating > 0 && widget.myRating != widget.savedRating
                  ? AppColors.primary
                  : AppColors.mutedForeground,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: RatingBar(
              value: widget.myRating.toDouble(),
              size: 36,
              onChanged: widget.submitting ? null : widget.onRatingChanged,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const AppFieldLabel('Chia sẻ cảm nhận', isOptional: true),
          // Grows from 3 to 6 lines, then scrolls inside the field.
          TextField(
            controller: widget.commentController,
            enabled: !widget.submitting,
            minLines: 3,
            maxLines: 6,
            maxLength: Comment.maxLength,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Ví dụ: Bánh mềm, vị vừa ăn',
              helperText: 'Mỗi lần gửi sẽ thêm một bình luận mới. Sửa bình luận cũ bằng nút ⋯ bên dưới.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Rebuilds on typing so the button enables as soon as there's text.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.commentController,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              final ratingChanged = widget.myRating >= 1 && widget.myRating != widget.savedRating;
              final canSubmit = hasText || ratingChanged;
              final ratingOnlyUpdate = !hasText && widget.savedRating > 0;
              return AppButton(
                label: ratingOnlyUpdate ? 'Cập nhật đánh giá' : 'Gửi đánh giá',
                isLoading: widget.submitting,
                onPressed: canSubmit ? widget.onSubmit : null,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _commentTile(Comment comment) {
    return _CommentTile(
      comment: comment,
      depth: 0,
      busyId: _busyId,
      onReplyTap: _toggleReply,
      replyingToId: _replyingToId,
      reply: _reply,
      onPostReply: (parentId) async {
        final content = _reply.text.trim();
        if (content.isEmpty) return;
        final ok = await _runBusy(parentId, () => widget.onReply(parentId, content));
        if (!ok || !mounted) return;
        setState(() {
          _replyingToId = null;
          _reply.clear();
        });
      },
      editingId: _editingId,
      edit: _edit,
      onEditTap: _toggleEdit,
      onSaveEdit: (c) async {
        final content = _edit.text.trim();
        if (content.isEmpty) return;
        final ok = await _runBusy(c.id, () => widget.onEdit(c, content));
        if (!ok || !mounted) return;
        setState(() {
          _editingId = null;
          _edit.clear();
        });
      },
      onDelete: (c) => _confirmDelete(context, c),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final recipe = widget.recipe;
    final totalComments = _countAll(widget.comments);
    final showList = !widget.commentsLoading && !widget.commentsError && widget.comments.isNotEmpty;

    // Fixed rows above the comments; the comments themselves are built
    // lazily by [ListView.builder] as they scroll into view.
    final header = <Widget>[
      _RatingSummary(rating: recipe.rating, breakdown: widget.ratingBreakdown),
      const SizedBox(height: AppSpacing.md),
      _reviewForm(theme),
      const SizedBox(height: AppSpacing.lg),
      _SectionHeader(
        title: 'Bình luận',
        count: widget.commentsLoading || widget.commentsError ? null : totalComments,
      ),
      const SizedBox(height: AppSpacing.sm),
      if (widget.commentsLoading)
        const _CommentsSkeleton()
      else if (widget.commentsError)
        StateMessage.error(message: 'Không thể tải bình luận.', onRetry: widget.onRetryComments)
      else if (widget.comments.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: Column(
            children: [
              const Icon(Icons.chat_bubble_outline, size: 32, color: AppColors.mutedForeground),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Chưa có bình luận nào. Hãy là người đầu tiên!',
                style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
              ),
            ],
          ),
        ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.base),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: header.length + (showList ? widget.comments.length : 0),
      itemBuilder: (context, index) =>
          index < header.length ? header[index] : _commentTile(widget.comments[index - header.length]),
    );
  }

  void _toggleReply(String commentId) {
    setState(() {
      _replyingToId = _replyingToId == commentId ? null : commentId;
      _reply.clear();
    });
  }

  void _toggleEdit(Comment comment) {
    setState(() {
      if (_editingId == comment.id) {
        _editingId = null;
        _edit.clear();
      } else {
        _editingId = comment.id;
        _edit.text = comment.content;
      }
    });
  }

  Future<void> _confirmDelete(BuildContext context, Comment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bình luận'),
        content: const Text('Bạn có chắc muốn xóa bình luận này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.destructive),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _runBusy(comment.id, () => widget.onDelete(comment));
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.depth,
    required this.busyId,
    required this.onReplyTap,
    required this.replyingToId,
    required this.reply,
    required this.onPostReply,
    required this.editingId,
    required this.edit,
    required this.onEditTap,
    required this.onSaveEdit,
    required this.onDelete,
  });

  final Comment comment;
  final int depth;

  /// Comment whose reply/edit/delete is in flight (see `_ReviewsTabState`).
  final String? busyId;
  final ValueChanged<String> onReplyTap;
  final String? replyingToId;
  final TextEditingController reply;
  final ValueChanged<String> onPostReply;
  final String? editingId;
  final TextEditingController edit;
  final ValueChanged<Comment> onEditTap;
  final ValueChanged<Comment> onSaveEdit;
  final ValueChanged<Comment> onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final isEditing = editingId == comment.id;
    final busy = busyId == comment.id;
    final isReply = depth > 0;
    final edited = comment.updatedAt != null && comment.updatedAt!.difference(comment.createdAt).inSeconds > 5;

    final body = Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(avatarUrl: comment.author?.avatarUrl, radius: isReply ? 14 : 18),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        comment.isMine ? 'Bạn' : (comment.author?.fullName ?? 'Người dùng'),
                        style: theme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '· ${_timeAgo(comment.createdAt)}${edited ? ' · đã sửa' : ''}',
                      style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                    ),
                    const Spacer(),
                    // A deleted comment (kept only because it has replies) can't be edited or deleted again.
                    if (comment.isMine && !comment.deleted && !busy)
                      SizedBox(
                        height: 24,
                        width: 32,
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.more_horiz, size: 18, color: AppColors.mutedForeground),
                          onSelected: (value) {
                            if (value == 'edit') onEditTap(comment);
                            if (value == 'delete') onDelete(comment);
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Sửa')),
                            PopupMenuItem(value: 'delete', child: Text('Xóa')),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                if (isEditing) ...[
                  TextField(
                    controller: edit,
                    decoration: const InputDecoration(hintText: 'Sửa bình luận...'),
                    maxLines: 3,
                    maxLength: Comment.maxLength,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => onEditTap(comment), child: const Text('Hủy')),
                      const SizedBox(width: AppSpacing.xs),
                      AppButton(
                        label: 'Lưu',
                        size: AppButtonSize.sm,
                        isLoading: busy,
                        onPressed: () => onSaveEdit(comment),
                      ),
                    ],
                  ),
                ] else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: comment.deleted ? null : AppColors.surfaceContainerLow,
                      border: comment.deleted ? Border.all(color: AppColors.border) : null,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(AppRadius.lg),
                        bottomLeft: Radius.circular(AppRadius.lg),
                        bottomRight: Radius.circular(AppRadius.lg),
                      ),
                    ),
                    child: Text(
                      comment.content,
                      style: comment.deleted
                          ? theme.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: AppColors.mutedForeground)
                          : theme.bodyMedium,
                    ),
                  ),
                // The backend refuses replies to a deleted comment.
                if (!comment.deleted && !isEditing)
                  TextButton.icon(
                    onPressed: () => onReplyTap(comment.id),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                      minimumSize: Size.zero,
                      // Default `padded` tap target: the button still looks
                      // compact but reserves a 48dp-tall touch area.
                      foregroundColor: AppColors.mutedForeground,
                    ),
                    icon: const Icon(Icons.reply, size: 16),
                    label: const Text('Phản hồi', style: TextStyle(fontSize: 12)),
                  ),
                if (replyingToId == comment.id && !comment.deleted) ...[
                  TextField(
                    controller: reply,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText:
                          'Phản hồi ${comment.isMine ? 'chính bạn' : (comment.author?.fullName ?? 'người dùng')}...',
                    ),
                    maxLines: 2,
                    maxLength: Comment.maxLength,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(onPressed: () => onReplyTap(comment.id), child: const Text('Hủy')),
                      const SizedBox(width: AppSpacing.xs),
                      AppButton(
                        label: 'Gửi',
                        size: AppButtonSize.sm,
                        isLoading: busy,
                        onPressed: () => onPostReply(comment.id),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final replies = [
      for (final child in comment.replies)
        _CommentTile(
          comment: child,
          depth: depth + 1,
          busyId: busyId,
          onReplyTap: onReplyTap,
          replyingToId: replyingToId,
          reply: reply,
          onPostReply: onPostReply,
          editingId: editingId,
          edit: edit,
          onEditTap: onEditTap,
          onSaveEdit: onSaveEdit,
          onDelete: onDelete,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        body,
        if (replies.isNotEmpty)
          // Thread line under the parent's avatar; nesting deeper than one
          // level isn't indented further so long threads keep their width.
          Container(
            margin: EdgeInsets.only(left: depth == 0 ? 17 : 0),
            padding: EdgeInsets.only(left: depth == 0 ? AppSpacing.md : 0),
            decoration: depth == 0
                ? const BoxDecoration(
                    border: Border(left: BorderSide(color: AppColors.border, width: 2)),
                  )
                : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: replies),
          ),
      ],
    );
  }
}

/// Big average + stars on the left, per-score bars on the right.
class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.rating, required this.breakdown});

  final Rating rating;
  final Map<int, int> breakdown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                rating.average.toStringAsFixed(1),
                style: theme.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
              RatingBar(value: rating.average, size: 16),
              const SizedBox(height: AppSpacing.xs),
              Text('${rating.count} đánh giá', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
            ],
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(width: 10, child: Text('$star', style: theme.bodySmall)),
                        const Icon(Icons.star_rounded, size: 14, color: AppColors.secondary),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            child: LinearProgressIndicator(
                              minHeight: 8,
                              value: rating.count == 0 ? 0 : (breakdown[star] ?? 0) / rating.count,
                              color: AppColors.secondary,
                              backgroundColor: AppColors.surfaceContainerHigh,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${breakdown[star] ?? 0}',
                            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Short Vietnamese relative time for comment headers.
String _timeAgo(DateTime time) {
  final diff = DateTime.now().difference(time.toLocal());
  if (diff.inMinutes < 1) return 'vừa xong';
  if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
  if (diff.inDays < 1) return '${diff.inHours} giờ trước';
  if (diff.inDays < 7) return '${diff.inDays} ngày trước';
  final local = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year}';
}

// ─── Loading placeholders ────────────────────────────────────────────────

/// Open-by-id placeholder (before any [Recipe] exists): 16:9 media slot,
/// tab bar, then the start of the ingredients tab (stats, author card,
/// ingredient list) — same paddings as the real screen.
class _RecipeDetailSkeleton extends StatelessWidget {
  const _RecipeDetailSkeleton();

  static Widget _stat() {
    return const Expanded(
      child: Column(
        children: [
          AppSkeleton.circle(size: 20),
          SizedBox(height: AppSpacing.xs),
          AppSkeleton(width: 48, height: 12, borderRadius: 6),
          SizedBox(height: 4),
          AppSkeleton(width: 36, height: 10, borderRadius: 5),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải công thức',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, 0),
            child: AspectRatio(aspectRatio: 16 / 9, child: AppSkeleton(borderRadius: AppRadius.lg)),
          ),
          // Tab bar: three labels.
          const SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(child: Center(child: AppSkeleton(width: 72, height: 14, borderRadius: 7))),
                Expanded(child: Center(child: AppSkeleton(width: 72, height: 14, borderRadius: 7))),
                Expanded(child: Center(child: AppSkeleton(width: 64, height: 14, borderRadius: 7))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(child: Row(children: [_stat(), _stat(), _stat(), _stat()])),
                const SizedBox(height: AppSpacing.md),
                const AppCard(
                  child: Row(
                    children: [
                      AppSkeleton.circle(size: 40),
                      SizedBox(width: AppSpacing.md),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppSkeleton(width: 80, height: 10, borderRadius: 5),
                          SizedBox(height: 6),
                          AppSkeleton(width: 130, height: 14, borderRadius: 7),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const AppSkeleton(width: 120, height: 16, borderRadius: 8),
                const SizedBox(height: AppSpacing.sm),
                const AppCard(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.xs),
                  child: _IngredientRowsSkeleton(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ingredient list rows (name left, quantity right, dividers between) for
/// the inside of the ingredients card while the full detail loads.
class _IngredientRowsSkeleton extends StatelessWidget {
  const _IngredientRowsSkeleton();

  static const _nameWidths = [140.0, 110.0, 160.0, 96.0];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải nguyên liệu',
      child: Column(
        children: [
          for (var i = 0; i < _nameWidths.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                children: [
                  AppSkeleton(width: _nameWidths[i], height: 14, borderRadius: 7),
                  const Spacer(),
                  const AppSkeleton(width: 48, height: 14, borderRadius: 7),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Instruction steps while the full detail loads: numbered dot + a few
/// lines of text per step.
class _StepsSkeleton extends StatelessWidget {
  const _StepsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải hướng dẫn',
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSkeleton.circle(size: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeleton(width: 120.0 + i * 20, height: 16, borderRadius: 8),
                        const SizedBox(height: AppSpacing.sm),
                        const LinesSkeleton(lines: 3),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Comment list while comments load: avatar + name + two lines of text.
class _CommentsSkeleton extends StatelessWidget {
  const _CommentsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải bình luận',
      child: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSkeleton.circle(size: 32),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeleton(width: 100.0 + i * 16, height: 12, borderRadius: 6),
                        const SizedBox(height: AppSpacing.sm),
                        const LinesSkeleton(lines: 2),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
