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
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/product_service.dart';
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
  final _comment = TextEditingController();
  int _myRating = 0;
  Map<int, int> _ratingBreakdown = const {};
  late int _servings;
  late Recipe _recipe;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe;
    _servings = _recipe.servings < 1 ? 1 : _recipe.servings;
    _loadRating();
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

  Future<void> _addIngredientToCart(String productId) async {
    final product = await _productService.getById(productId);
    if (!mounted) return;
    CartScope.of(context).addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  Future<void> _submitRating() async {
    if (_myRating < 1) return;
    try {
      await _recipeService.submitRating(_recipe.id, _myRating);
      final stats = await _recipeService.getRatingStats(_recipe.id);
      if (!mounted) return;
      setState(() {
        _recipe = _recipe.copyWith(rating: stats.rating);
        _ratingBreakdown = stats.breakdown;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đăng đánh giá')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final theme = Theme.of(context).textTheme;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(recipe.title),
          actions: [
            IconButton(
              icon: Icon(recipe.isBookmarked ? Icons.bookmark : Icons.bookmark_border),
              onPressed: () async {
                try {
                  final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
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
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Nguyên liệu'),
              Tab(text: 'Hướng dẫn'),
              Tab(text: 'Đánh giá'),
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
                  _ReviewsTab(
                    recipe: recipe,
                    ratingBreakdown: _ratingBreakdown,
                    commentController: _comment,
                    myRating: _myRating,
                    onRatingChanged: (value) => setState(() => _myRating = value),
                    onSubmit: _submitRating,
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
        InkWell(
          onTap: () => context.push(RoutePaths.customerBakerStaffProfile, extra: recipe.bakerStaffId),
          child: Row(
            children: [
              const CircleAvatar(radius: 16, backgroundColor: AppColors.muted, child: Icon(Icons.person, size: 18)),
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
            children: [for (final tool in recipe.tools) Chip(label: Text(tool))],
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
  });

  final Recipe recipe;

  /// Score (1-5) -> how many ratings had that score, from
  /// [RecipeService.getRatingStats] — the backend has no breakdown endpoint.
  final Map<int, int> ratingBreakdown;
  final TextEditingController commentController;
  final int myRating;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;

  @override
  State<_ReviewsTab> createState() => _ReviewsTabState();
}

class _ReviewsTabState extends State<_ReviewsTab> {
  String? _replyingToId;
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final recipe = widget.recipe;
    final ratingCount = recipe.rating.count;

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
        AppInput(controller: widget.commentController, label: 'Thêm bình luận', maxLines: 3),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: 'Đăng đánh giá', onPressed: widget.onSubmit),
        const SizedBox(height: AppSpacing.lg),
        Text('Bình luận (${recipe.comments.length})', style: theme.titleMedium),
        for (final comment in recipe.comments)
          _CommentTile(
            comment: comment,
            depth: 0,
            onReplyTap: _toggleReply,
            replyingToId: _replyingToId,
            reply: _reply,
            onPostReply: () {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã đăng phản hồi (giả lập)')));
              setState(() {
                _replyingToId = null;
                _reply.clear();
              });
            },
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
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.depth,
    required this.onReplyTap,
    required this.replyingToId,
    required this.reply,
    required this.onPostReply,
  });

  final Comment comment;
  final int depth;
  final ValueChanged<String> onReplyTap;
  final String? replyingToId;
  final TextEditingController reply;
  final VoidCallback onPostReply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(left: depth * AppSpacing.xl.toDouble(), top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(radius: 14, backgroundColor: AppColors.muted, child: Icon(Icons.person, size: 14)),
              const SizedBox(width: AppSpacing.sm),
              Text(comment.authorName, style: theme.labelLarge),
              if (comment.stars > 0) ...[
                const SizedBox(width: AppSpacing.xs),
                RatingBar(value: comment.stars.toDouble(), size: 14),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(comment.content, style: theme.bodySmall),
                TextButton(
                  onPressed: () => onReplyTap(comment.id),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                  child: const Text('Phản hồi', style: TextStyle(fontSize: 12)),
                ),
                if (replyingToId == comment.id) ...[
                  TextField(controller: reply, decoration: const InputDecoration(hintText: 'Viết phản hồi...'), maxLines: 2),
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppButton(label: 'Gửi', size: AppButtonSize.sm, onPressed: onPostReply),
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
            ),
        ],
      ),
    );
  }
}
