import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../constants/app_role.dart';
import 'auth_session.dart';
import 'route_paths.dart';

import '../../features/guest/screens/guest_home_screen.dart';
import '../../features/guest/screens/login_screen.dart';
import '../../features/guest/screens/register_screen.dart';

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

import '../../features/store/store_shell.dart';
import '../../features/store/screens/store_dashboard_screen.dart';
import '../../features/store/screens/store_campaigns_screen.dart';
import '../../features/store/screens/store_trends_screen.dart';
import '../../features/store/screens/store_ai_forecast_screen.dart';
import '../../features/store/screens/store_reports_screen.dart';

/// Maps each role-scoped branch's root path to the role that may access it,
/// used by the redirect guard below.
const _roleRootPrefixes = <String, AppRole>{
  '/learner': AppRole.learner,
  '/baker': AppRole.baker,
  '/store': AppRole.store,
};

GoRouter buildAppRouter(AuthSession session) {
  return GoRouter(
    initialLocation: RoutePaths.guestHome,
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.matchedLocation;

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

      return null;
    },
    routes: [
      GoRoute(path: RoutePaths.guestHome, builder: (context, state) => const GuestHomeScreen()),
      GoRoute(path: RoutePaths.login, builder: (context, state) => const LoginScreen()),
      GoRoute(path: RoutePaths.register, builder: (context, state) => const RegisterScreen()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => LearnerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.learnerHome, builder: (context, state) => const LearnerHomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.learnerExplore, builder: (context, state) => const LearnerExploreScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.learnerSaved, builder: (context, state) => const LearnerSavedScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.learnerAiSuggestions, builder: (context, state) => const LearnerAiSuggestionsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.learnerProfile, builder: (context, state) => const LearnerProfileScreen()),
          ]),
        ],
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => BakerShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerDashboard, builder: (context, state) => const BakerDashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerRecipes, builder: (context, state) => const BakerRecipesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerCreate, builder: (context, state) => const BakerCreateScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerAiVideo, builder: (context, state) => const BakerAiVideoScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.bakerProfile, builder: (context, state) => const BakerProfileScreen()),
          ]),
        ],
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => StoreShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.storeDashboard, builder: (context, state) => const StoreDashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.storeCampaigns, builder: (context, state) => const StoreCampaignsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.storeTrends, builder: (context, state) => const StoreTrendsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.storeAiForecast, builder: (context, state) => const StoreAiForecastScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: RoutePaths.storeReports, builder: (context, state) => const StoreReportsScreen()),
          ]),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(child: Text('Route not found: ${state.uri}')),
    ),
  );
}
