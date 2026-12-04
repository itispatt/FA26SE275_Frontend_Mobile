/// Centralized route path constants — mirrors the style of
/// `src/config/routes.ts` on the web (`ROUTES.*`), adapted to the mobile
/// role set (guest / customer).
class RoutePaths {
  RoutePaths._();

  // Guest (unauthenticated)
  static const guestHome = '/guest';
  static const login = '/login';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const forgotPassword = '/forgot-password';

  /// Profile completion after sign-in — outside the shell, no bottom nav.
  static const customerCompleteProfile = '/customer/complete-profile';

  // Customer shell tabs
  static const customerHome = '/customer';
  static const customerRecipes = '/customer/recipes';
  static const customerShop = '/customer/shop';
  static const customerCart = '/customer/cart';
  static const customerProfile = '/customer/profile';

  // Recipes (nested under /customer/recipes)
  static const customerRecipeDetail = '/customer/recipes/detail';
  static const customerBakerStaffProfile = '/customer/recipes/baker';
  static const customerVideoExtraction = '/customer/recipes/video-extraction';

  // Shop (nested under /customer/shop)
  /// Route pattern (has the `:id` placeholder) — register this with GoRouter.
  /// To navigate, use [customerProductDetailOf] instead.
  static const customerProductDetail = '/customer/shop/product/:id';
  static String customerProductDetailOf(String id) => '/customer/shop/product/${Uri.encodeComponent(id)}';

  // Cart / checkout / orders (nested under /customer/cart)
  static const customerCheckout = '/customer/cart/checkout';
  static const customerOrderHistory = '/customer/cart/orders';
  static const customerOrderDetail = '/customer/cart/orders/detail';

  // AI
  static const customerAiIngredients = '/customer/ai/ingredients';
  static const customerAiCamera = '/customer/ai/camera';
  static const customerAiVerify = '/customer/ai/verify';

  /// Same screen as the [customerAiCamera] tab, but registered top-level so
  /// screens outside the shell (e.g. [customerAiIngredients]) can `push` it
  /// and await the detected ingredients. Pushing the shell tab path from
  /// outside the shell crashes go_router with duplicate page keys.
  static const customerAiScan = '/customer/ai/scan';

  // Profile extras
  static const customerBookmarks = '/customer/bookmarks';
  static const customerNotifications = '/customer/notifications';
  static const customerLoyaltyHistory = '/customer/loyalty';
  static const customerRequestQuote = '/customer/request-quote';

  /// Route pattern for one wholesale request — navigate with
  /// [customerRequestQuoteDetailOf].
  static const customerRequestQuoteDetail = '/customer/request-quote/:id';
  static String customerRequestQuoteDetailOf(String id) => '/customer/request-quote/${Uri.encodeComponent(id)}';
}
