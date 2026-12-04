import 'package:go_router/go_router.dart';

import '../../../core/api/recipe_service.dart';
import '../../../core/routing/route_paths.dart';
import '../../quotes/domain/entities/quote_request.dart';
import '../domain/entities/notification.dart';

/// Opens what [notification] refers to. Shared by the notifications screen
/// and the live snackbar's "Xem" action so both land on the same page.
///
/// `refId` is the id of the `refType` object (BE `NotificationEventListener`):
/// an order / request-quote id opens directly; a comment / rating id is first
/// resolved to its recipe. Returns `false` when there is nothing to open
/// (no `refId`, or a type customers have no page for). Throws with a
/// user-facing message when the target can't be loaded (e.g. deleted comment).
Future<bool> openNotificationTarget(
  GoRouter router,
  AppNotification notification, {
  RecipeService? recipeService,
}) async {
  final refId = notification.refId;
  if (refId == null || refId.isEmpty) {
    // A quote update without an id still has an obvious place to go.
    if (notification.refType != NotificationRefType.requestQuote) return false;
    router.push(RoutePaths.customerRequestQuote);
    return true;
  }

  switch (notification.refType) {
    case NotificationRefType.order:
      router.push(RoutePaths.customerOrderDetail, extra: refId);
      return true;
    case NotificationRefType.comment:
      final recipeId = await (recipeService ?? RecipeService()).getCommentRecipeId(refId);
      // The detail screen loads `GET /recipes/{id}` itself from the id.
      router.push(RoutePaths.customerRecipeDetail, extra: recipeId);
      return true;
    case NotificationRefType.rating:
      final recipeId = await (recipeService ?? RecipeService()).getRatingRecipeId(refId);
      router.push(RoutePaths.customerRecipeDetail, extra: recipeId);
      return true;
    case NotificationRefType.requestQuote:
      // The detail screen pops with the loaded request when "Sửa" is tapped;
      // the edit form lives on the list screen, so open it there.
      final editQuote = await router.push<QuoteRequest>(RoutePaths.customerRequestQuoteDetailOf(refId));
      if (editQuote != null) router.push(RoutePaths.customerRequestQuote, extra: editQuote);
      return true;
    case NotificationRefType.product:
      return false;
  }
}
