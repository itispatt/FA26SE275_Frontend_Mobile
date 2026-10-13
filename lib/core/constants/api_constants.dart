/// Base URL and endpoint paths for the future real backend. No service makes
/// a real HTTP call yet (every service is mock-data-backed) — these constants
/// are referenced only in each service's `// TODO: call the real API` comment,
/// so swapping a service from mock to Dio later is a one-line change.
class ApiConstants {
  ApiConstants._();

  static const baseUrl = 'https://api.bakeai.example.com/v1';

  static const login = '/auth/login';
  static const register = '/auth/register';
  static const verifyRegistration = '/auth/register/verify';
  static const resendRegistrationCode = '/auth/register/resend';
  static const requestPasswordReset = '/auth/password/forgot';
  static const verifyPasswordResetCode = '/auth/password/verify';
  static const resetPassword = '/auth/password/reset';
  static const resendPasswordResetCode = '/auth/password/resend';

  static const recipes = '/recipes';
  static const bakerStaffProfiles = '/baker-staff';
  static const recipeBookmarks = '/recipes/bookmarks';

  static const products = '/products';

  static const orders = '/orders';

  static const notifications = '/notifications';

  static const quotes = '/quotes';

  static const profile = '/profile';
  static const hobbies = '/profile/hobbies';
}
