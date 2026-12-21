import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'auth_session.dart';
import 'route_paths.dart';

import '../../features/products/domain/entities/product.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../features/recipes/data/models/recipe_suggestion_models.dart';
import '../../features/cart/domain/entities/cart.dart';

import '../../features/auth/presentation/pages/guest_home_screen.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/auth/presentation/pages/register_screen.dart';
import '../../features/auth/presentation/pages/verify_email_screen.dart';
import '../../features/auth/presentation/pages/forgot_password_screen.dart';
import '../../features/onboarding/presentation/pages/profile_completion_screen.dart';

import '../../features/customer/customer_shell.dart';
import '../../features/customer/presentation/pages/customer_home_screen.dart';
import '../../features/recipes/presentation/pages/customer_recipes_screen.dart';
import '../../features/recipes/presentation/pages/customer_recipe_detail_screen.dart';
import '../../features/recipes/presentation/pages/customer_bakerstaff_profile_screen.dart';
import '../../features/recipes/presentation/pages/customer_video_extraction_screen.dart';
import '../../features/products/presentation/pages/customer_shop_screen.dart';
import '../../features/products/presentation/pages/customer_product_detail_screen.dart';
import '../../features/cart/presentation/pages/customer_cart_screen.dart';
import '../../features/cart/presentation/pages/customer_checkout_screen.dart';
import '../../features/orders/presentation/pages/customer_order_history_screen.dart';
import '../../features/orders/presentation/pages/customer_order_detail_screen.dart';
import '../../features/profile/presentation/pages/customer_profile_screen.dart';
import '../../features/recipes/presentation/pages/customer_ai_ingredient_screen.dart';
import '../../features/recipes/presentation/pages/customer_ai_camera_screen.dart';
import '../../features/recipes/presentation/pages/customer_ai_verify_screen.dart';
import '../../features/recipes/presentation/pages/customer_bookmarks_screen.dart';
import '../../features/notifications/presentation/pages/customer_notifications_screen.dart';
import '../../features/quotes/presentation/pages/customer_request_quote_screen.dart';
import '../../features/quotes/presentation/pages/customer_request_quote_detail_screen.dart';
import '../../features/quotes/domain/entities/quote_request.dart';
import '../../features/loyalty/presentation/pages/customer_loyalty_history_screen.dart';

GoRouter buildAppRouter(AuthSession session) {
  return GoRouter(
    // AuthSession.restore() runs before runApp, so a restored customer
    // lands on their home instead of the guest landing page.
    initialLocation: session.isAuthenticated ? RoutePaths.customerHome : RoutePaths.guestHome,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.matchedLocation;
      final inCustomer = path.startsWith('/customer');

      // Guest guard: unauthenticated users may only see guest/auth routes.
      if (!inCustomer) return null;
      if (!session.isAuthenticated) return RoutePaths.login;

      // Profile completion gate: every customer route leads to the
      // completion screen until it's done, and that screen bounces home
      // once it isn't needed any more.
      final onCompletion = path == RoutePaths.customerCompleteProfile;
      if (session.needsProfileCompletion && !onCompletion) return RoutePaths.customerCompleteProfile;
      if (!session.needsProfileCompletion && onCompletion) return RoutePaths.customerHome;
      return null;
    },
    routes: [
      GoRoute(path: RoutePaths.guestHome, builder: (context, state) => const GuestHomeScreen()),
      GoRoute(path: RoutePaths.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: RoutePaths.register, builder: (context, state) => const RegisterScreen()),
      GoRoute(path: RoutePaths.verifyEmail, builder: (context, state) => const VerifyEmailScreen()),
      GoRoute(path: RoutePaths.forgotPassword, builder: (context, state) => const ForgotPasswordScreen()),
      GoRoute(
        path: RoutePaths.customerCompleteProfile,
        builder: (context, state) => const ProfileCompletionScreen(),
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => CustomerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerHome, builder: (context, state) => const CustomerHomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerRecipes, builder: (context, state) => const CustomerRecipesScreen()),
          ]),
          // AI Scan is the center hero tab, not a normal AppNavTab — see
          // `AppBottomNav`. It stays a shell branch (rather than a pushed
          // route) so the bottom nav remains mounted while it's active.
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerAiCamera, builder: (context, state) => const CustomerAiCameraScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerShop, builder: (context, state) => const CustomerShopScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerProfile, builder: (context, state) => const CustomerProfileScreen()),
          ]),
        ],
      ),

      // Cart is reached via the AppBar cart icon (pushed on top of the
      // active tab), not a bottom-nav tab — see `CartIconButton`.
      GoRoute(
        path: RoutePaths.customerCart,
        builder: (context, state) => const CustomerCartScreen(),
        routes: [
          GoRoute(
            path: 'checkout',
            builder: (context, state) => CustomerCheckoutScreen(request: state.extra as CheckoutRequest?),
          ),
          GoRoute(
            path: 'orders',
            builder: (context, state) => const CustomerOrderHistoryScreen(),
            routes: [
              GoRoute(
                path: 'detail',
                builder: (context, state) => CustomerOrderDetailScreen(orderId: state.extra as String),
              ),
            ],
          ),
        ],
      ),

      GoRoute(
        path: RoutePaths.customerAiIngredients,
        builder: (context, state) =>
            CustomerAiIngredientScreen(initialSelected: state.extra as List<SelectedIngredient>?),
      ),
      // Pushed AI-Scan (no bottom nav, pops the detected ingredients back to
      // the caller). Must stay top-level: pushing the shell's own
      // `customerAiCamera` from outside the shell duplicates the shell page
      // key — see the note above the recipe-detail route below.
      GoRoute(path: RoutePaths.customerAiScan, builder: (context, state) => const CustomerAiCameraScreen()),
      GoRoute(path: RoutePaths.customerAiVerify, builder: (context, state) => const CustomerAiVerifyScreen()),
      GoRoute(path: RoutePaths.customerBookmarks, builder: (context, state) => const CustomerBookmarksScreen()),
      GoRoute(path: RoutePaths.customerNotifications, builder: (context, state) => const CustomerNotificationsScreen()),
      GoRoute(path: RoutePaths.customerLoyaltyHistory, builder: (context, state) => const CustomerLoyaltyHistoryScreen()),
      GoRoute(
        path: RoutePaths.customerRequestQuote,
        // `extra` (optional): a fully loaded request to open straight in the
        // edit form — used when "Sửa" is tapped on a detail screen that was
        // reached from a notification rather than from this list.
        builder: (context, state) =>
            CustomerRequestQuoteScreen(
              initialEditQuote: state.extra is QuoteRequest ? state.extra as QuoteRequest : null,
              initialItem: state.extra is QuoteItem ? state.extra as QuoteItem : null,
            ),
      ),
      GoRoute(
        path: RoutePaths.customerRequestQuoteDetail,
        builder: (context, state) => CustomerRequestQuoteDetailScreen(quoteId: state.pathParameters['id']!),
      ),

      // Top-level (not nested under the Recipes/Shop shell branches): each is
      // reached from screens outside its "owning" tab too (home, bookmarks,
      // notifications, ...). Nesting them under a StatefulShellBranch's own
      // GoRoute made go_router re-synthesize that branch's already-mounted
      // IndexedStack page when pushed from elsewhere, producing two pages
      // with the same key and crashing with
      // `'!keyReservation.contains(key)'`.
      GoRoute(
        path: RoutePaths.customerRecipeDetail,
        builder: (context, state) => CustomerRecipeDetailScreen.fromExtra(state.extra),
      ),
      GoRoute(
        path: RoutePaths.customerVideoExtraction,
        builder: (context, state) =>
            CustomerVideoExtractionScreen(request: state.extra as VideoExtractionRequest),
      ),
      GoRoute(
        path: RoutePaths.customerBakerStaffProfile,
        builder: (context, state) {
          final recipe = state.extra as Recipe;
          return CustomerBakerStaffProfileScreen(
            bakerStaffId: recipe.bakerStaffId,
            name: recipe.bakerStaffName,
            avatarUrl: recipe.bakerStaffAvatarUrl,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.customerProductDetail,
        builder: (context, state) => CustomerProductDetailScreen(
          productId: state.pathParameters['id']!,
          // `extra` is only a fast path (already-loaded product from the shop
          // / home list). It's absent on a deep link or after the app is
          // restored, in which case the screen fetches the product by id.
          initialProduct: state.extra is Product ? state.extra as Product : null,
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Không tìm thấy đường dẫn: ${state.uri}')),
    ),
  );
}
