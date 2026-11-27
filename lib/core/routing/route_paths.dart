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
  static const customerRecipeEdit = '/customer/recipes/edit';

  // Shop (nested under /customer/shop)
  static const customerProductDetail = '/customer/shop/product';

  // Cart / checkout / orders (nested under /customer/cart)
  static const customerCheckout = '/customer/cart/checkout';
  static const customerOrderHistory = '/customer/cart/orders';
  static const customerOrderDetail = '/customer/cart/orders/detail';

  // AI
  static const customerAiIngredients = '/customer/ai/ingredients';
  static const customerAiCamera = '/customer/ai/camera';
  static const customerAiVerify = '/customer/ai/verify';

  // Profile extras
  static const customerBookmarks = '/customer/bookmarks';
  static const customerNotifications = '/customer/notifications';
  static const customerLoyaltyHistory = '/customer/loyalty';
  static const customerRequestQuote = '/customer/request-quote';
}
