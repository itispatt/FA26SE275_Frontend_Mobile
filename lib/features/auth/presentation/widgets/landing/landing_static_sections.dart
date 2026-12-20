import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/routing/route_paths.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radius.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../../../shared/widgets/app_logo.dart';
import 'landing_common.dart';

const _sectionPadding = EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.xxl);

// ─── Features ────────────────────────────────────────────────────────────

class LandingFeaturesSection extends StatelessWidget {
  const LandingFeaturesSection({super.key});

  static const _features = [
    (
      icon: Icons.play_circle_outline_rounded,
      title: 'Công thức có video từng bước',
      body: 'Xem từng bước, nguyên liệu và dụng cụ cần chuẩn bị. Lưu lại món bạn thích để làm sau.',
    ),
    (
      icon: Icons.photo_camera_outlined,
      title: 'AI gợi ý món từ nguyên liệu',
      body: 'Chụp ảnh nguyên liệu đang có, AI nhận diện và gợi ý công thức phù hợp.',
    ),
    (
      icon: Icons.shopping_bag_outlined,
      title: 'Mua nguyên liệu, giao tận nơi',
      body: 'Đặt nguyên liệu và dụng cụ trong ứng dụng. Thanh toán khi nhận hàng hoặc chuyển khoản.',
    ),
    (
      icon: Icons.inventory_2_outlined,
      title: 'Đặt sỉ và tích điểm',
      body: 'Gửi yêu cầu đặt số lượng lớn cho cửa hàng. Mua hàng để tích điểm thưởng.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LandingSectionHeader(title: 'Mọi thứ cho căn bếp của bạn'),
          for (var i = 0; i < _features.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.base),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Icon(_features[i].icon, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_features[i].title, style: theme.titleMedium?.copyWith(fontWeight: AppTypography.semibold)),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _features[i].body,
                          style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── How it works ────────────────────────────────────────────────────────

class LandingStepsSection extends StatelessWidget {
  const LandingStepsSection({super.key});

  static const _steps = [
    (title: 'Tạo tài khoản', body: 'Đăng ký bằng email và nhập mã xác minh gửi về hộp thư.'),
    (title: 'Cho biết sở thích', body: 'Chọn món bạn thích và trình độ làm bánh của bạn.'),
    (title: 'Bắt đầu làm bánh', body: 'Nhận gợi ý công thức hợp với bạn và mua nguyên liệu ngay trong ứng dụng.'),
  ];

  static const _dotSize = 32.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LandingSectionHeader(title: 'Bắt đầu trong 3 bước'),
          for (var i = 0; i < _steps.length; i++)
            // Vertical timeline: numbered dot, connector line down to the
            // next dot (none after the last step). The row sizes to its text;
            // the connector is a Positioned that stretches to that height,
            // so no IntrinsicHeight (it under-measured wrapped text and
            // overflowed on small screens).
            Stack(
              children: [
                if (i < _steps.length - 1)
                  Positioned(
                    left: _dotSize / 2 - 1,
                    top: _dotSize,
                    bottom: 0,
                    child: Container(width: 2, color: AppColors.primaryContainer),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: _dotSize,
                      height: _dotSize,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      child: Text(
                        '${i + 1}',
                        style: theme.labelLarge?.copyWith(color: AppColors.primaryForeground),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: 4, bottom: i < _steps.length - 1 ? AppSpacing.lg : 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _steps[i].title,
                              style: theme.titleMedium?.copyWith(fontWeight: AppTypography.semibold),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              _steps[i].body,
                              style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ─── FAQ ─────────────────────────────────────────────────────────────────

class LandingFaqSection extends StatelessWidget {
  const LandingFaqSection({super.key});

  static const _faqs = [
    (
      q: 'Dùng ứng dụng có mất phí không?',
      a: 'Đăng ký và xem công thức đều miễn phí. Các tính năng AI dùng điểm thưởng: tài khoản mới được tặng '
          'điểm chào mừng, và bạn tích thêm điểm mỗi khi mua hàng.',
    ),
    (
      q: 'Có những cách thanh toán nào?',
      a: 'Bạn có thể thanh toán khi nhận hàng, hoặc chuyển khoản ngay lúc đặt đơn.',
    ),
    (
      q: 'Phí giao hàng được tính thế nào?',
      a: 'Phí giao hàng được tính theo địa chỉ nhận hàng và hiện rõ ở bước thanh toán, trước khi bạn đặt đơn.',
    ),
    (
      q: 'Tôi muốn mua số lượng lớn thì làm sao?',
      a: 'Gửi yêu cầu đặt sỉ trong ứng dụng, chọn sản phẩm và số lượng. Bạn xem được giá dự kiến '
          'ngay sau khi gửi, nhân viên sẽ xác nhận và lên đơn cho bạn.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LandingSectionHeader(title: 'Câu hỏi thường gặp'),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  Theme(
                    // ExpansionTile draws its own top/bottom borders when
                    // open; the dividers above already separate the rows.
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      title: Text(_faqs[i].q, style: theme.titleSmall?.copyWith(fontWeight: AppTypography.semibold)),
                      iconColor: AppColors.primary,
                      collapsedIconColor: AppColors.mutedForeground,
                      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.base,
                        0,
                        AppSpacing.base,
                        AppSpacing.base,
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _faqs[i].a,
                          style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Closing CTA + footer ────────────────────────────────────────────────

class LandingClosingSection extends StatelessWidget {
  const LandingClosingSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _sectionPadding,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.xxl),
            ),
            child: Column(
              children: [
                Text(
                  'Sẵn sàng vào bếp?',
                  style: AppTypography.display(fontSize: AppTypography.xl2, color: AppColors.primaryForeground),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Tạo tài khoản miễn phí và nhận điểm thưởng chào mừng.',
                  style: theme.bodyMedium?.copyWith(color: AppColors.primaryForeground.withValues(alpha: 0.9)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                LandingCtaButton(
                  label: 'Đăng ký miễn phí',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.go(RoutePaths.register),
                ),
              ],
            ),
          ),
        ),
        Container(
          color: AppColors.surfaceContainerLow,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding, vertical: AppSpacing.lg),
          child: Column(
            children: [
              const AppLogo(size: 28),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Công thức, nguyên liệu và cộng đồng làm bánh trong một ứng dụng.',
                style: theme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('© ${DateTime.now().year} BakeAI', style: theme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
