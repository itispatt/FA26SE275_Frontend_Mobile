import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';

/// Records the signed-in customer's recipe interactions for the backend's
/// recommendation engine — backed by `RecipeInteractionController`
/// (`/api/v1/customers/me/interaction-history`). Write-only: nothing here is
/// shown in the UI. Bookmark and rating events are logged by the backend
/// itself when their own endpoints are called, so only views need a call.
class InteractionHistoryService {
  InteractionHistoryService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  /// `POST /api/v1/customers/me/interaction-history/views/{recipeId}`.
  ///
  /// Fire-and-forget: never throws and never blocks the caller, since a
  /// missed view is not worth surfacing to the user. The backend ignores a
  /// repeat view of the same recipe within 30 minutes. Pass [recommId] only
  /// when the recipe was opened from the recommendation list.
  Future<void> recordView(String recipeId, {String? recommId}) async {
    try {
      final trimmed = recommId?.trim();
      await _dio.post<dynamic>(
        ApiConstants.customersMeInteractionViews(recipeId),
        queryParameters: (trimmed == null || trimmed.isEmpty) ? null : {'recommId': trimmed},
      );
    } catch (_) {
      // Intentionally swallowed — see doc comment.
    }
  }
}
