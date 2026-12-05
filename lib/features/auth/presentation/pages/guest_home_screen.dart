import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_logo.dart';
import '../widgets/landing/landing_common.dart';
import '../widgets/landing/landing_data_sections.dart';
import '../widgets/landing/landing_hero.dart';
import '../widgets/landing/landing_static_sections.dart';

/// Landing page for guests (`/guest`, the first screen when signed out).
/// Sections, top to bottom: hero + primary CTA, live stats, recipe
/// categories, best-rated recipes, features, 3 steps, community comments,
/// FAQ, closing CTA + footer. Data comes only from endpoints the BE serves
/// without a token (see `LandingService`); anything that needs an account
/// opens a sign-in prompt instead.
///
/// A sticky "Đăng ký miễn phí" bar slides in once the hero's CTAs have
/// scrolled away, and hides again near the bottom where the closing CTA is.
class GuestHomeScreen extends StatefulWidget {
  const GuestHomeScreen({super.key});

  @override
  State<GuestHomeScreen> createState() => _GuestHomeScreenState();
}

class _GuestHomeScreenState extends State<GuestHomeScreen> {
  final _scrollController = ScrollController();
  final _heroKey = GlobalKey();
  bool _showStickyCta = false;

  /// Distance from the end of the scroll range within which the closing CTA
  /// is on screen, so the sticky bar would only duplicate it.
  static const _closingCtaZone = 320.0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateStickyCta);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _updateStickyCta() {
    final heroHeight = _heroKey.currentContext?.size?.height ?? 0;
    final position = _scrollController.position;
    final show = heroHeight > 0 &&
        position.pixels > heroHeight &&
        position.pixels < position.maxScrollExtent - _closingCtaZone;
    if (show != _showStickyCta) setState(() => _showStickyCta = show);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const AppLogo(size: 28),
        centerTitle: false,
        backgroundColor: AppColors.primaryContainer,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        actions: [
          TextButton(
            onPressed: () => context.go(RoutePaths.login),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Đăng nhập'),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LandingHero(key: _heroKey),
                const LandingStatsStrip(),
                const SizedBox(height: AppSpacing.xxl),
                const LandingCategoriesSection(),
                const LandingFeaturedRecipesSection(),
                const LandingFeaturesSection(),
                const LandingStepsSection(),
                const LandingCommunitySection(),
                const LandingFaqSection(),
                const LandingClosingSection(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: !_showStickyCta,
              child: AnimatedSlide(
                offset: _showStickyCta ? Offset.zero : const Offset(0, 1),
                duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                curve: _showStickyCta ? Curves.easeOut : Curves.easeIn,
                child: _StickyCtaBar(visible: _showStickyCta),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyCtaBar extends StatelessWidget {
  const _StickyCtaBar({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    // Off-screen bar stays out of the accessibility tree too.
    return ExcludeSemantics(
      excluding: !visible,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.background,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(color: AppColors.foreground.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, -4)),
          ],
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.md,
            AppSpacing.screenPadding,
            AppSpacing.md,
          ),
          child: LandingCtaButton(label: 'Đăng ký miễn phí', onPressed: () => context.go(RoutePaths.register)),
        ),
      ),
    );
  }
}
