import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/api/landing_service.dart';
import '../../../../../core/routing/route_paths.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radius.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../../../shared/widgets/skeleton.dart';
import 'landing_common.dart';

/// Above-the-fold block: value proposition and the page's primary CTA.
class LandingHero extends StatelessWidget {
  const LandingHero({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.primaryContainer, AppColors.surfaceContainerLow, AppColors.background],
          stops: [0, 0.65, 1],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        AppSpacing.xl,
        AppSpacing.screenPadding,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bakery_dining_outlined, size: 16, color: AppColors.primary),
                const SizedBox(width: AppSpacing.xs),
                Text('Cộng đồng làm bánh tại nhà', style: theme.labelMedium?.copyWith(color: AppColors.primary)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          Semantics(
            header: true,
            child: Text(
              'Làm bánh ngon hơn, mỗi ngày',
              style: AppTypography.display(fontSize: AppTypography.xl3, color: AppColors.foreground).copyWith(height: 1.2),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Công thức có video từng bước, AI gợi ý món từ nguyên liệu bạn có, '
            'và mua đủ nguyên liệu ngay trong một ứng dụng.',
            style: theme.bodyLarge?.copyWith(color: AppColors.mutedForeground, height: 1.5),
          ),
          const SizedBox(height: AppSpacing.lg),
          LandingCtaButton(label: 'Đăng ký miễn phí', onPressed: () => context.go(RoutePaths.register)),
          const SizedBox(height: AppSpacing.sm),
          LandingCtaButton(
            label: 'Tôi đã có tài khoản',
            variant: AppButtonVariant.outline,
            onPressed: () => context.go(RoutePaths.login),
          ),
        ],
      ),
    );
  }
}

/// Social proof strip: published recipes, categories and ratings, each the
/// BE's `totalElements`. A number that failed to load or is 0 is left out;
/// the whole strip disappears if none are left.
class LandingStatsStrip extends StatefulWidget {
  const LandingStatsStrip({super.key});

  @override
  State<LandingStatsStrip> createState() => _LandingStatsStripState();
}

class _LandingStatsStripState extends State<LandingStatsStrip> {
  late final Future<LandingStats> _future = LandingService().getStats();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<LandingStats>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _StatsFrame(
            children: [
              for (var i = 0; i < 3; i++)
                const Expanded(
                  child: Column(
                    children: [
                      AppSkeleton(width: 48, height: 24),
                      SizedBox(height: AppSpacing.xs),
                      AppSkeleton(width: 64, height: 12),
                    ],
                  ),
                ),
            ],
          );
        }
        final stats = snapshot.data;
        final items = [
          (stats?.recipeCount, 'công thức'),
          (stats?.categoryCount, 'danh mục'),
          (stats?.ratingCount, 'lượt đánh giá'),
        ].where((e) => (e.$1 ?? 0) > 0).toList();
        if (items.isEmpty) return const SizedBox.shrink();
        return _StatsFrame(
          children: [
            for (final (value, label) in items) Expanded(child: _StatItem(value: value!, label: label)),
          ],
        );
      },
    );
  }
}

class _StatsFrame extends StatelessWidget {
  const _StatsFrame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.base, horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: children),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final number = _groupThousands(value);
    return Semantics(
      label: '$number $label',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            number,
            style: AppTypography.display(fontSize: AppTypography.xl2, color: AppColors.primary)
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  /// `1250` -> `1.250`, same grouping as `formatVnd`.
  static String _groupThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
