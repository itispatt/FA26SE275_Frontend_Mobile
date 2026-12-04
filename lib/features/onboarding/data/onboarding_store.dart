import 'package:shared_preferences/shared_preferences.dart';
import '../../profile/domain/entities/customer_profile.dart';

/// Phone pattern the backend enforces on `PUT /users/me`.
final phonePattern = RegExp(r'^(0|\+84)\d{9,10}$');

/// Strips the spaces/dashes/dots people type into phone numbers, so the
/// value matches [phonePattern] (BE guide: "bỏ dấu cách/gạch trước khi gửi").
String normalizePhone(String input) => input.replaceAll(RegExp(r'[\s\-.]'), '');

/// Decides whether a signed-in customer must see the profile-completion
/// screen. The backend keeps no "onboarding seen" flag, so it is stored
/// locally per user id (several accounts on one device don't mix).
class OnboardingStore {
  static String _key(String userId) => 'onboardingSeen:$userId';

  /// Required fields — checked against real backend data, so a customer
  /// missing one is asked again on any device until they fill it in.
  static bool isMissingRequired(CustomerProfile profile) =>
      !phonePattern.hasMatch(normalizePhone(profile.phone)) || profile.skillLevel == null;

  Future<bool> hasSeen(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(userId)) ?? false;
  }

  Future<void> markSeen(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(userId), true);
  }

  /// Shown when a required field is missing (no skip), or once per account
  /// on this device so optional fields get offered (with "Để sau").
  Future<bool> needsCompletion(String userId, CustomerProfile profile) async {
    if (isMissingRequired(profile)) return true;
    return !await hasSeen(userId);
  }
}
