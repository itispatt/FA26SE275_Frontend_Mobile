/// Centralized route path constants — mirrors the style of
/// `src/config/routes.ts` on the web (`ROUTES.*`), adapted to the mobile
/// role set (guest / learner / baker).
class RoutePaths {
  RoutePaths._();

  // Guest (unauthenticated)
  static const guestHome = '/guest';
  static const login = '/login';
  static const register = '/register';

  // Learner
  static const learnerHome = '/learner';
  static const learnerExplore = '/learner/explore';
  static const learnerSaved = '/learner/saved';
  static const learnerAiSuggestions = '/learner/ai-suggestions';
  static const learnerProfile = '/learner/profile';

  // Baker
  static const bakerDashboard = '/baker';
  static const bakerRecipes = '/baker/recipes';
  static const bakerCreate = '/baker/create';
  static const bakerAiVideo = '/baker/ai-video';
  static const bakerProfile = '/baker/profile';
}
