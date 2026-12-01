import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/rating_bar.dart';
import '../../../../shared/widgets/recipe_video_player.dart';
import '../../../../shared/widgets/step_card.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/interaction_history_service.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/comment.dart';
import '../../domain/entities/recipe.dart';

final _leadingNumber = RegExp(r'^[\d.]+');

/// Scales the leading numeric portion of a free-form quantity like "500g" or
/// "4" by [factor], keeping the trailing unit text as-is.
String _scaleQuantity(String quantity, double factor) {
  final match = _leadingNumber.firstMatch(quantity);
  if (match == null) return quantity;
  final number = double.tryParse(match.group(0)!);
  if (number == null) return quantity;
  final scaled = number * factor;
  final formatted = scaled == scaled.roundToDouble() ? scaled.toStringAsFixed(0) : scaled.toStringAsFixed(1);
  return '$formatted${quantity.substring(match.end)}';
}

class CustomerRecipeDetailScreen extends StatefulWidget {
  const CustomerRecipeDetailScreen({super.key, required this.recipe});

  final Recipe recipe;

  @override
  State<CustomerRecipeDetailScreen> createState() => _CustomerRecipeDetailScreenState();
}

class _CustomerRecipeDetailScreenState extends State<CustomerRecipeDetailScreen> {
  final _productService = ProductService();
  final _recipeService = RecipeService();
  final _interactionService = InteractionHistoryService();
  bool _viewRecorded = false;
  final _comment = TextEditingController();
  int _myRating = 0;
  Map<int, int> _ratingBreakdown = const {};
  late int _servings;
  late Recipe _recipe;
  List<Comment> _comments = const [];
  bool _commentsLoading = true;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _servings = _recipe.servings < 1 ? 1 : _recipe.servings;
    _loadRating();
    _loadComments();
    _syncBookmark();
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
    _interactionService.recordView(_recipe.id, recommId: _recipe.recommId);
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

  /// Mirrors [_loadRating]: a comment-loading hiccup shouldn't interrupt
  /// browsing the rest of the recipe, so this fails quietly to an empty list
  /// rather than surfacing a SnackBar on every screen open.
  Future<void> _loadComments() async {
    try {
      final comments = await _recipeService.getComments(_recipe.id);
      if (!mounted) return;
      setState(() {
        _comments = comments;
        _commentsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _commentsLoading = false);
    }
  }

  /// The recipe passed in from the list card has a default/unset [Recipe.rating]
  /// (the search endpoint doesn't return one) — fetch the real average/count/
  /// breakdown and the signed-in customer's own score from `/recipe-ratings`.
  Future<void> _loadRating() async {
    try {
      final results = await Future.wait([_recipeService.getRatingStats(_recipe.id), _recipeService.getMyRating(_recipe.id)]);
      if (!mounted) return;
      final stats = results[0] as RecipeRatingStats;
      final mine = results[1] as MyRecipeRating?;
      setState(() {
        _recipe = _recipe.copyWith(rating: stats.rating);
        _ratingBreakdown = stats.breakdown;
        _myRating = mine?.score ?? 0;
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
        title: const Text('Xoá công thức?'),
        content: const Text('Công thức cá nhân này sẽ bị xoá vĩnh viễn. Điểm đã dùng để tạo sẽ không được hoàn.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Huỷ')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.destructive),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _recipeService.deleteRecipe(_recipe.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xoá công thức')));
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _addIngredientToCart(String productId) async {
    final product = await _productService.getById(productId);
    if (!mounted) return;
    CartScope.of(context).addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  /// Submits the star rating (if the user picked one) and posts the comment
  /// text (if any) as a new top-level comment — both live in the same "Viết
  /// đánh giá" form, but are two independent backend calls.
  Future<void> _submitReview() async {
    final content = _comment.text.trim();
    if (_myRating < 1 && content.isEmpty) return;
    try {
      if (_myRating >= 1) {
        await _recipeService.submitRating(_recipe.id, _myRating, recommId: _recipe.recommId);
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đăng đánh giá')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _postReply(String parentId, String content) async {
    try {
      await _recipeService.createComment(_recipe.id, content, parentId: parentId);
      await _loadComments();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _editComment(Comment comment, String content) async {
    try {
      await _recipeService.updateComment(comment.id, content);
      await _loadComments();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _deleteComment(Comment comment) async {
    try {
      await _recipeService.deleteComment(comment.id);
      await _loadComments();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final theme = Theme.of(context).textTheme;

    // A PERSONAL recipe is private to its owner — nobody else can rate or
    // comment on it, so the reviews tab would only ever be empty.
    final showReviews = !recipe.isPersonal;

    return DefaultTabController(
      length: showReviews ? 3 : 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(recipe.title),
          actions: [
            if (recipe.isPersonal)
              IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xoá công thức', onPressed: _deleteRecipe),
            IconButton(
              icon: Icon(recipe.isBookmarked ? Icons.bookmark : Icons.bookmark_border),
              onPressed: () async {
                try {
                  final isBookmarked = await _recipeService.toggleBookmark(recipe.id, recommId: recipe.recommId);
                  if (!mounted) return;
                  setState(() => _recipe = recipe.copyWith(isBookmarked: isBookmarked));
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                }
              },
              tooltip: 'Lưu',
            ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Nguyên liệu'),
              const Tab(text: 'Hướng dẫn'),
              if (showReviews) const Tab(text: 'Đánh giá'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (recipe.videoUrl != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.base, AppSpacing.base, 0),
                child: RecipeVideoPlayer(videoUrl: recipe.videoUrl!, thumbnailUrl: recipe.thumbnailUrl),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  _IngredientsTab(
                    recipe: recipe,
                    textTheme: theme,
                    servings: _servings,
                    onServingsChanged: (value) => setState(() => _servings = value),
                    onAddToCart: _addIngredientToCart,
                  ),
                  _InstructionsTab(recipe: recipe),
                  if (showReviews) _ReviewsTab(
                    recipe: recipe,
                    ratingBreakdown: _ratingBreakdown,
                    commentController: _comment,
                    myRating: _myRating,
                    onRatingChanged: (value) => setState(() => _myRating = value),
                    onSubmit: _submitReview,
                    comments: _comments,
                    commentsLoading: _commentsLoading,
                    onReply: _postReply,
                    onEdit: _editComment,
                    onDelete: _deleteComment,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IngredientsTab extends StatelessWidget {
  const _IngredientsTab({
    required this.recipe,
    required this.textTheme,
    required this.servings,
    required this.onServingsChanged,
    required this.onAddToCart,
  });

  final Recipe recipe;
  final TextTheme textTheme;
  final int servings;
  final ValueChanged<int> onServingsChanged;
  final ValueChanged<String> onAddToCart;

  @override
  Widget build(BuildContext context) {
    final theme = textTheme;
    final factor = recipe.servings < 1 ? 1.0 : servings / recipe.servings;
    final hasUncataloged = recipe.ingredients.any((i) => !i.inCatalog) || recipe.uncatalogedTools.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        if (recipe.videoUrl == null && recipe.imageUrls.isNotEmpty) ...[
          SizedBox(
            height: 180,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: PageView.builder(
                itemCount: recipe.imageUrls.length,
                itemBuilder: (context, index) => Image.network(
                  recipe.imageUrls[index],
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: AppColors.muted,
                    child: const Icon(Icons.broken_image_outlined, size: 32, color: AppColors.mutedForeground),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        // The AppBar truncates long titles to one line — show it in full here.
        Text(recipe.title, style: theme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(recipe.description, style: theme.bodyMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppBadge(label: recipe.difficulty.label, variant: AppBadgeVariant.outline),
            AppBadge(label: 'Chuẩn bị ${recipe.prepTimeMinutes} phút', variant: AppBadgeVariant.secondary, icon: Icons.schedule),
            AppBadge(
              label: 'Nướng ${recipe.bakeTimeMinutes} phút',
              variant: AppBadgeVariant.secondary,
              icon: Icons.local_fire_department_outlined,
            ),
            AppBadge(label: '${recipe.servings} phần ăn', variant: AppBadgeVariant.secondary, icon: Icons.people_outline),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (recipe.isPersonal)
          _PersonalRecipeNotice(hasUncataloged: hasUncataloged)
        else
        InkWell(
          onTap: () => context.push(RoutePaths.customerBakerStaffProfile, extra: recipe),
          child: Row(
            children: [
              UserAvatar(avatarUrl: recipe.bakerStaffAvatarUrl, radius: 16),
              const SizedBox(width: AppSpacing.sm),
              Text('Bởi ${recipe.bakerStaffName}', style: theme.bodyMedium),
              const Spacer(),
              RatingBar(value: recipe.rating.average),
              const SizedBox(width: 4),
              Text('(${recipe.rating.count})', style: theme.bodySmall),
            ],
          ),
        ),
        const Divider(height: AppSpacing.lg),
        Text('Nguyên liệu', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Text('Số phần ăn', style: theme.titleMedium),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: servings > 1 ? () => onServingsChanged(servings - 1) : null,
            ),
            Text('$servings', style: theme.titleMedium),
            IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => onServingsChanged(servings + 1)),
          ],
        ),
        const Divider(),
        for (final ingredient in recipe.ingredients)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                const Icon(Icons.circle, size: 6, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${ingredient.name} — ${_scaleQuantity(ingredient.quantity, factor)}',
                    style: theme.bodyMedium,
                  ),
                ),
                if (recipe.isPersonal && !ingredient.inCatalog)
                  const AppBadge(label: 'AI tạo · chưa duyệt', variant: AppBadgeVariant.outline),
                if (ingredient.productId != null)
                  TextButton.icon(
                    onPressed: () => onAddToCart(ingredient.productId!),
                    icon: const Icon(Icons.add_shopping_cart_outlined, size: 16),
                    label: const Text('Thêm'),
                  ),
              ],
            ),
          ),
        if (recipe.tools.isNotEmpty) ...[
          const Divider(height: AppSpacing.lg),
          Text('Dụng cụ', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final tool in recipe.tools)
                recipe.isPersonal && recipe.uncatalogedTools.contains(tool)
                    ? Chip(
                        avatar: const Icon(Icons.help_outline, size: 16, color: AppColors.mutedForeground),
                        label: Text('$tool · chưa duyệt'),
                      )
                    : Chip(label: Text(tool)),
            ],
          ),
        ],
      ],
    );
  }
}

/// Replaces the "Bởi `baker`" row for a PERSONAL recipe (the author is the
/// viewer themself), and explains the "chưa duyệt" markers on items AI video
/// extraction added to the catalog that staff haven't approved yet.
class _PersonalRecipeNotice extends StatelessWidget {
  const _PersonalRecipeNotice({required this.hasUncataloged});

  final bool hasUncataloged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppBadge(label: 'Công thức cá nhân · chỉ mình bạn thấy', variant: AppBadgeVariant.primary, icon: Icons.lock_outline),
        if (hasUncataloged) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Một số nguyên liệu/dụng cụ do AI tạo mới và đang chờ cửa hàng duyệt.',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          ),
        ],
      ],
    );
  }
}

class _InstructionsTab extends StatelessWidget {
  const _InstructionsTab({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final steps = [...recipe.steps]..sort((a, b) => a.stepNumber.compareTo(b.stepNumber));

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        Text('Hướng dẫn thực hiện', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        for (final step in steps)
          Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: StepCard(step: step)),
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
    required this.comments,
    required this.commentsLoading,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
  });

  final Recipe recipe;

  /// Score (1-5) -> how many ratings had that score, from
  /// [RecipeService.getRatingStats] — the backend has no breakdown endpoint.
  final Map<int, int> ratingBreakdown;
  final TextEditingController commentController;
  final int myRating;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;
  final List<Comment> comments;
  final bool commentsLoading;
  final void Function(String parentId, String content) onReply;
  final void Function(Comment comment, String content) onEdit;
  final void Function(Comment comment) onDelete;

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  String? _replyingToId;
  String? _editingId;
  final _reply = TextEditingController();
  final _edit = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    _edit.dispose();
    super.dispose();
  }

  int _countAll(List<Comment> comments) =>
      comments.fold(0, (sum, c) => sum + 1 + _countAll(c.replies));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final recipe = widget.recipe;
    final ratingCount = recipe.rating.count;
    final totalComments = _countAll(widget.comments);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Text(recipe.rating.average.toStringAsFixed(1), style: theme.headlineMedium),
                RatingBar(value: recipe.rating.average, size: 16),
                Text('$ratingCount đánh giá', style: theme.bodySmall),
              ],
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                children: [
                  for (var star = 5; star >= 1; star--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Text('$star', style: theme.bodySmall),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: ratingCount == 0 ? 0 : (widget.ratingBreakdown[star] ?? 0) / ratingCount,
                              color: AppColors.secondary,
                              backgroundColor: AppColors.muted,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text('${widget.ratingBreakdown[star] ?? 0}', style: theme.bodySmall),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const Divider(height: AppSpacing.lg),
        Text('Viết đánh giá', style: theme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        RatingBar(value: widget.myRating.toDouble(), size: 28, onChanged: widget.onRatingChanged),
        const SizedBox(height: AppSpacing.sm),
        AppInput(controller: widget.commentController, label: 'Thêm bình luận', maxLines: 3, maxLength: Comment.maxLength),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: 'Đăng đánh giá', onPressed: widget.onSubmit),
        const SizedBox(height: AppSpacing.lg),
        Text('Bình luận ($totalComments)', style: theme.titleMedium),
        if (widget.commentsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (widget.comments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text('Chưa có bình luận nào.', style: theme.bodySmall),
          )
        else
          for (final comment in widget.comments)
            _CommentTile(
              comment: comment,
              depth: 0,
              onReplyTap: _toggleReply,
              replyingToId: _replyingToId,
              reply: _reply,
              onPostReply: (parentId) {
                final content = _reply.text.trim();
                if (content.isEmpty) return;
                widget.onReply(parentId, content);
                setState(() {
                  _replyingToId = null;
                  _reply.clear();
                });
              },
              editingId: _editingId,
              edit: _edit,
              onEditTap: _toggleEdit,
              onSaveEdit: (c) {
                final content = _edit.text.trim();
                if (content.isEmpty) return;
                widget.onEdit(c, content);
                setState(() {
                  _editingId = null;
                  _edit.clear();
                });
              },
              onDelete: (c) => _confirmDelete(context, c),
            ),
      ],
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
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete(comment);
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.depth,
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
    return Padding(
      padding: EdgeInsets.only(left: depth * AppSpacing.xl.toDouble(), top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserAvatar(avatarUrl: comment.author?.avatarUrl, radius: 14),
              const SizedBox(width: AppSpacing.sm),
              Text(
                comment.isMine ? 'Bạn' : (comment.author?.fullName ?? 'Người dùng'),
                style: theme.labelLarge,
              ),
              const Spacer(),
              // A deleted comment (kept only because it has replies) can't be edited or deleted again.
              if (comment.isMine && !comment.deleted)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_horiz, size: 18),
                  onSelected: (value) {
                    if (value == 'edit') onEditTap(comment);
                    if (value == 'delete') onDelete(comment);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Sửa')),
                    PopupMenuItem(value: 'delete', child: Text('Xóa')),
                  ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isEditing) ...[
                  TextField(
                    controller: edit,
                    decoration: const InputDecoration(hintText: 'Sửa bình luận...'),
                    maxLines: 3,
                    maxLength: Comment.maxLength,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppButton(
                      label: 'Lưu',
                      size: AppButtonSize.sm,
                      onPressed: () => onSaveEdit(comment),
                    ),
                  ),
                ] else
                  Text(
                    comment.content,
                    style: comment.deleted
                        ? theme.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: AppColors.mutedForeground)
                        : theme.bodySmall,
                  ),
                // The backend refuses replies to a deleted comment.
                if (!comment.deleted)
                  TextButton(
                    onPressed: () => onReplyTap(comment.id),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                    child: const Text('Phản hồi', style: TextStyle(fontSize: 12)),
                  ),
                if (replyingToId == comment.id && !comment.deleted) ...[
                  TextField(
                    controller: reply,
                    decoration: const InputDecoration(hintText: 'Viết phản hồi...'),
                    maxLines: 2,
                    maxLength: Comment.maxLength,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppButton(
                      label: 'Gửi',
                      size: AppButtonSize.sm,
                      onPressed: () => onPostReply(comment.id),
                    ),
                  ),
                ],
              ],
            ),
          ),
          for (final child in comment.replies)
            _CommentTile(
              comment: child,
              depth: depth + 1,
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
        ],
      ),
    );
  }
}
