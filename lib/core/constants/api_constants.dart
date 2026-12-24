import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Base URL and endpoint paths for the backend. Every path below is the real
/// backend's (see `FE/API_REFERENCE.md` and the BE source).
class ApiConstants {
  ApiConstants._();

  /// `.env`'s `API_BASE_URL` wins when set (required for a real/staging
  /// backend, or a physical device — there's no way to auto-detect a dev
  /// machine's LAN IP, so that case still needs a manual value). With no
  /// override, falls back to `.env`'s `API_BASE_URL_ANDROID_EMULATOR` or
  /// `API_BASE_URL_LOCAL`, picked by platform — see `.env.example` for why
  /// those two addresses differ. No literal URL lives in source at all; a
  /// missing key fails loudly instead of silently picking a baked-in value.
  static String get baseUrl {
    final override = dotenv.env['API_BASE_URL'];
    if (override != null && override.isNotEmpty) return override;

    final key = (!kIsWeb && Platform.isAndroid) ? 'API_BASE_URL_ANDROID_EMULATOR' : 'API_BASE_URL_LOCAL';
    final value = dotenv.env[key];
    if (value == null || value.isEmpty) {
      throw StateError('$key is not set. Copy .env.example to .env and fill it in.');
    }
    return value;
  }

  static const authBase = '/api/v1/auth/';
  static const login = '/api/v1/auth/login';
  static const register = '/api/v1/auth/register';
  static const resendVerification = '/api/v1/auth/resend-verification';
  static const verifyEmail = '/api/v1/auth/verify-email';
  static const forgotPassword = '/api/v1/auth/forgot-password';
  static const verifyPasswordResetCode = '/api/v1/auth/forgot-password/verify';
  static const resetPassword = '/api/v1/auth/reset-password';
  static const refresh = '/api/v1/auth/refresh';
  static const logout = '/api/v1/auth/logout';

  static const usersMe = '/api/v1/users/me';
  static const usersMeAvatar = '/api/v1/users/me/avatar';

  static const customersMe = '/api/v1/customers/me';
  static const customersMeHobbies = '/api/v1/customers/me/hobbies';
  static const customersMeAllergens = '/api/v1/customers/me/allergens';
  static const customersMeDiet = '/api/v1/customers/me/diet';

  /// Active allergens only (`AllergenController`), any signed-in role.
  static const allergens = '/api/v1/allergens';
  static const customersMeAddresses = '/api/v1/customers/me/addresses';

  /// Real backend paths — see `BE`'s `CustomerLoyaltyController`.
  static const customersMeLoyalty = '/api/v1/customers/me/loyalty';
  static const customersMeLoyaltyTransactions = '/api/v1/customers/me/loyalty/transactions';

  /// Real backend path — see `BE`'s `RecipeInteractionController`.
  static String customersMeInteractionViews(String recipeId) =>
      '/api/v1/customers/me/interaction-history/views/$recipeId';

  static const hobbies = '/api/v1/hobbies';

  /// Real backend path — see `BE`'s `RecipeController`.
  static const recipes = '/api/v1/recipes';
  static const recipeSearch = '/api/v1/recipes/search';

  /// Real backend path — AI (Gemini) turns an uploaded video into a PERSONAL
  /// recipe (CUSTOMER only, costs loyalty points). Takes a `mediaId` from
  /// [mediaVideosComplete], never the file itself.
  static const recipeVideoExtractions = '/api/v1/recipes/video-extractions';

  /// `GET` — poll one extraction job (the POST above only returns a `jobId`).
  static String recipeVideoExtractionJob(String jobId) => '$recipeVideoExtractions/jobs/$jobId';

  /// `GET` — quality (summary, warnings, sources) recorded when a recipe was
  /// extracted from a video (owner only, 403 otherwise).
  static String recipeExtractionQuality(String recipeId) => '$recipeVideoExtractions/recipes/$recipeId/quality';

  /// Real backend path — step 1 of the presigned video upload: `{fileName,
  /// contentType, size}` → `{uploadId, uploadUrl, contentType, expiresAt}`.
  /// MP4/MOV/WebM ≤ 100MB. The multipart `POST /media/videos` is gone.
  static const mediaVideosPresign = '/api/v1/media/videos/presign';

  /// Real backend path — step 3: `{uploadId}` → the media (`id` = `mediaId`).
  static const mediaVideosComplete = '/api/v1/media/videos/complete';

  /// Real backend path — see `BE`'s `ToolController` (catalog, `?search=`).
  static const tools = '/api/v1/tools';

  /// Real backend path — see `BE`'s `RecipeCategoryController`.
  static const recipeCategories = '/api/v1/recipe-categories';

  /// Real backend paths — see `BE`'s `RecipeBookmarkController` /
  /// `RecipeRatingController` / `RecipeCommentController`.
  static const recipeBookmarks = '/api/v1/recipe-bookmarks';
  static const recipeRatings = '/api/v1/recipe-ratings';
  static const recipeComments = '/api/v1/recipe-comments';

  /// Real backend paths — see `BE`'s `RecipeSuggestionController`.
  static const recipeSuggestions = '/api/v1/recipe-suggestions';

  /// Measurement-unit catalog (`MeasurementUnitController`); paged, PUBLISHED by default.
  static const units = '/api/v1/units';
  static const recipeSuggestionIngredients = '/api/v1/recipe-suggestions/ingredients';
  static const recipeSuggestionImageRecognize = '/api/v1/recipe-suggestions/images/recognize';

  /// Real backend path — see `BE`'s `RecipeRecommendationController` (CUSTOMER only).
  static const recipeRecommendations = '/api/v1/recommendations/recipes';

  /// Real backend path — note no `/v1` segment, unlike every other module
  /// (see `API_REFERENCE.md` anomaly 1).
  static const products = '/api/products';

  /// Real backend path — same missing-`/v1` anomaly as [products].
  static const productCategories = '/api/product-categories';

  static const orders = '/api/v1/orders';
  static const ordersMe = '/api/v1/orders/me';

  /// Refunds and complaints — `CustomerSupportRequestController`.
  static String orderSupportRequests(String orderId) => '$orders/$orderId/support-requests';
  static String orderRefundEligibility(String orderId) => '$orders/$orderId/refund-eligibility';
  static String orderRefundRequests(String orderId) => '$orders/$orderId/refund-requests';
  static String orderComplaints(String orderId) => '$orders/$orderId/complaints';
  static const supportEvidences = '/api/v1/support-requests/evidences';

  static const carts = '/api/v1/carts';
  static const shippingCities = '/api/v1/shipping/cities';
  static const shippingRates = '/api/v1/shipping/rates';

  /// Real backend paths — see `BE`'s `CustomerVoucherController`.
  /// `available` is documented as public but `SecurityConfig` ends in
  /// `.anyRequest().authenticated()`, so it needs the bearer token in practice.
  static const vouchersAvailable = '/api/v1/vouchers/available';
  static const vouchersValidate = '/api/v1/vouchers/validate';

  /// `POST /orders/preview-points` — `CustomerOrderController.previewPoints`.
  static const ordersPreviewPoints = '/api/v1/orders/preview-points';

  /// Optional `.env` keys `PAYOS_RETURN_URL` / `PAYOS_CANCEL_URL`: the same
  /// two URLs the backend gives PayOS, so the in-app PayOS page can close
  /// itself when PayOS redirects there. Both blank is fine — the page is then
  /// closed by hand, and the order's status (not this URL) says if it was paid.
  static List<String> get payosReturnUrls => [
    for (final key in const ['PAYOS_RETURN_URL', 'PAYOS_CANCEL_URL'])
      if ((dotenv.env[key] ?? '').trim().isNotEmpty) dotenv.env[key]!.trim(),
  ];

  /// `POST /payments/orders/{orderId}/payos-link` — `PaymentController`.
  static String paymentsPayosLink(String orderId) => '/api/v1/payments/orders/$orderId/payos-link';

  /// Real backend path — see `BE`'s `NotificationController`.
  static const notifications = '/api/v1/notifications';

  /// Real backend path — see `BE`'s `CustomerRequestQuoteController`.
  static const requestQuotes = '/api/v1/request-quotes';
}
