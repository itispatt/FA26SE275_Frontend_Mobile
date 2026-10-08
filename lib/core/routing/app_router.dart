import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'auth_session.dart';
import 'route_paths.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/recipe.dart';

import '../../features/guest/screens/guest_home_screen.dart';
import '../../features/guest/screens/login_screen.dart';
import '../../features/guest/screens/register_screen.dart';

<<<<<<< Updated upstream
import '../../features/learner/learner_shell.dart';
import '../../features/learner/screens/learner_home_screen.dart';
import '../../features/learner/screens/learner_explore_screen.dart';
import '../../features/learner/screens/learner_saved_screen.dart';
import '../../features/learner/screens/learner_ai_suggestions_screen.dart';
import '../../features/learner/screens/learner_profile_screen.dart';

import '../../features/baker/baker_shell.dart';
import '../../features/baker/screens/baker_dashboard_screen.dart';
import '../../features/baker/screens/baker_recipes_screen.dart';
import '../../features/baker/screens/baker_create_screen.dart';
import '../../features/baker/screens/baker_ai_video_screen.dart';
import '../../features/baker/screens/baker_profile_screen.dart';

=======
import '../../features/customer/customer_shell.dart';
import '../../features/customer/screens/customer_home_screen.dart';
import '../../features/customer/screens/customer_recipes_screen.dart';
import '../../features/customer/screens/customer_recipe_detail_screen.dart';
import '../../features/customer/screens/customer_bakerstaff_profile_screen.dart';
import '../../features/customer/screens/customer_shop_screen.dart';
import '../../features/customer/screens/customer_product_detail_screen.dart';
import '../../features/customer/screens/customer_cart_screen.dart';
import '../../features/customer/screens/customer_checkout_screen.dart';
import '../../features/customer/screens/customer_order_history_screen.dart';
import '../../features/customer/screens/customer_order_detail_screen.dart';
import '../../features/customer/screens/customer_profile_screen.dart';
import '../../features/customer/screens/customer_ai_ingredient_screen.dart';
import '../../features/customer/screens/customer_ai_camera_screen.dart';
import '../../features/customer/screens/customer_ai_verify_screen.dart';
>>>>>>> Stashed changes

/// Maps each role-scoped branch's root path to the role that may access it,
/// used by the redirect guard below.
const _roleRootPrefixes = <String, AppRole>{
  '/learner': AppRole.learner,
  '/baker': AppRole.baker,
};

GoRouter buildAppRouter(AuthSession session) {
  return GoRouter(
    initialLocation: RoutePaths.guestHome,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.matchedLocation;
<<<<<<< Updated upstream

      // Guest guard: unauthenticated users may only see guest/auth routes.
      final requiredRole = _roleRootPrefixes.entries
          .firstWhere(
            (entry) => path.startsWith(entry.key),
            orElse: () => const MapEntry('', AppRole.guest),
          )
          .value;

      if (requiredRole == AppRole.guest) return null;

      if (!session.isAuthenticated) return RoutePaths.login;
      if (session.role != requiredRole) return RoutePaths.login;

=======
      final inCustomer = path.startsWith('/customer');

      // Guest guard: unauthenticated users may only see guest/auth routes.
      if (!inCustomer) return null;
      if (!session.isAuthenticated) return RoutePaths.login;
>>>>>>> Stashed changes
      return null;
    },
    routes: [
      GoRoute(path: RoutePaths.guestHome, builder: (context, state) => const GuestHomeScreen()),
      GoRoute(path: RoutePaths.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: RoutePaths.register, builder: (context, state) => const RegisterScreen()),
<<<<<<< Updated upstream
=======
      GoRoute(path: RoutePaths.verifyEmail, builder: (context, state) => const VerifyEmailScreen()),
      GoRoute(path: RoutePaths.forgotPassword, builder: (context, state) => const ForgotPasswordScreen()),
>>>>>>> Stashed changes

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => CustomerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerHome, builder: (context, state) => const CustomerHomeScreen()),
          ]),
          StatefulShellBranch(routes: [
<<<<<<< Updated upstream
            GoRoute(path: RoutePaths.bakerRecipes, builder: (context, state) => const BakerRecipesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerCreate, builder: (context, state) => const BakerCreateScreen()),
=======
            GoRoute(
              path: RoutePaths.customerRecipes,
              builder: (context, state) => const CustomerRecipesScreen(),
              routes: [
                GoRoute(
                  path: 'detail',
                  builder: (context, state) => CustomerRecipeDetailScreen(recipe: state.extra as Recipe),
                ),
                GoRoute(
                  path: 'baker',
                  builder: (context, state) => CustomerBakerStaffProfileScreen(bakerStaffId: state.extra as String),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RoutePaths.customerShop,
              builder: (context, state) => const CustomerShopScreen(),
              routes: [
                GoRoute(
                  path: 'product',
                  builder: (context, state) => CustomerProductDetailScreen(product: state.extra as Product),
                ),
              ],
            ),
>>>>>>> Stashed changes
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: RoutePaths.customerCart,
              builder: (context, state) => const CustomerCartScreen(),
              routes: [
                GoRoute(path: 'checkout', builder: (context, state) => const CustomerCheckoutScreen()),
                GoRoute(
                  path: 'orders',
                  builder: (context, state) => const CustomerOrderHistoryScreen(),
                  routes: [
                    GoRoute(
                      path: 'detail',
                      builder: (context, state) => CustomerOrderDetailScreen(order: state.extra as Order),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.customerProfile, builder: (context, state) => const CustomerProfileScreen()),
          ]),
        ],
      ),

      GoRoute(path: RoutePaths.customerAiIngredients, builder: (context, state) => const CustomerAiIngredientScreen()),
      GoRoute(path: RoutePaths.customerAiCamera, builder: (context, state) => const CustomerAiCameraScreen()),
      GoRoute(path: RoutePaths.customerAiVerify, builder: (context, state) => const CustomerAiVerifyScreen()),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Route not found: ${state.uri}')),
    ),
  );
}
